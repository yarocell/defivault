;; DeFi Vault Protocol Contract
;; A decentralized yield farming vault with instant lending on Stacks blockchain

;; Constants
(define-constant VAULT-MASTER tx-sender)
(define-constant ERR-MASTER-ONLY (err u200))
(define-constant ERR-VAULT-EMPTY (err u201))
(define-constant ERR-HARVEST-FAILED (err u202))
(define-constant ERR-INVALID-DEPOSIT (err u203))
(define-constant ERR-STRATEGY-FAILED (err u204))
(define-constant ERR-VAULT-LOCKED (err u205))
(define-constant ERR-INSUFFICIENT-TOKENS (err u206))
(define-constant ERR-VAULT-OFFLINE (err u207))
(define-constant ERR-TOKEN-MATH-ERROR (err u208))
(define-constant ERR-INSUFFICIENT-REWARDS (err u209))
(define-constant ERR-HARVEST-BLOCKED (err u210))

;; Vault performance fee (0.05% = 5 basis points)
(define-constant PERFORMANCE-FEE u5)
(define-constant PERFORMANCE-BASE u10000)

;; Data Variables
(define-data-var vault-deposits uint u0)
(define-data-var harvested-rewards uint u0)
(define-data-var vault-active bool true)
(define-data-var harvest-in-progress bool false)

;; Maps
(define-map vault-depositors principal uint)
(define-map depositor-tokens principal uint)

;; Events
(define-data-var last-harvest-id uint u0)

;; Read-only functions
(define-read-only (get-depositor-balance (depositor principal))
  (default-to u0 (map-get? vault-depositors depositor))
)

(define-read-only (get-depositor-tokens (depositor principal))
  (default-to u0 (map-get? depositor-tokens depositor))
)

(define-read-only (get-vault-deposits)
  (var-get vault-deposits)
)

(define-read-only (get-harvested-rewards)
  (var-get harvested-rewards)
)

(define-read-only (calculate-performance-fee (amount uint))
  (/ (* amount PERFORMANCE-FEE) PERFORMANCE-BASE)
)

(define-read-only (get-vault-balance)
  (stx-get-balance (as-contract tx-sender))
)

(define-read-only (is-vault-active)
  (var-get vault-active)
)

;; Private functions
(define-private (mint-vault-tokens (depositor principal) (amount uint))
  (let ((current-tokens (get-depositor-tokens depositor))
        (total-supply (var-get vault-deposits))
        (available-balance (get-vault-balance)))
    (if (is-eq available-balance u0)
        ERR-VAULT-EMPTY
        (let ((new-tokens (if (is-eq total-supply u0)
                            amount
                            (/ (* amount total-supply) available-balance))))
          (map-set depositor-tokens depositor (+ current-tokens new-tokens))
          (ok new-tokens))))
)

(define-private (burn-vault-tokens (depositor principal) (tokens uint))
  (let ((current-tokens (get-depositor-tokens depositor)))
    (if (>= current-tokens tokens)
        (begin
          (map-set depositor-tokens depositor (- current-tokens tokens))
          (ok true))
        ERR-INSUFFICIENT-TOKENS))
)

;; Public functions

;; Deposit into vault
(define-public (deposit-to-vault (amount uint))
  (let ((current-balance (get-depositor-balance tx-sender)))
    (if (not (var-get vault-active))
        ERR-VAULT-OFFLINE
        (begin
          (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
          (map-set vault-depositors tx-sender (+ current-balance amount))
          (var-set vault-deposits (+ (var-get vault-deposits) amount))
          (try! (mint-vault-tokens tx-sender amount))
          (ok true))))
)

;; Withdraw from vault
(define-public (withdraw-from-vault (tokens uint))
  (let ((depositor-token-amount (get-depositor-tokens tx-sender))
        (total-tokens (var-get vault-deposits))
        (withdrawal-amount (if (is-eq total-tokens u0)
                             u0
                             (/ (* tokens (get-vault-balance)) total-tokens))))
    (if (> tokens depositor-token-amount)
        ERR-INSUFFICIENT-TOKENS
        (begin
          (try! (burn-vault-tokens tx-sender tokens))
          (try! (as-contract (stx-transfer? withdrawal-amount tx-sender tx-sender)))
          (let ((current-balance (get-depositor-balance tx-sender)))
            (map-set vault-depositors tx-sender (if (>= current-balance withdrawal-amount)
                                                      (- current-balance withdrawal-amount)
                                                      u0)))
          (var-set vault-deposits (if (>= (var-get vault-deposits) withdrawal-amount)
                                     (- (var-get vault-deposits) withdrawal-amount)
                                     u0))
          (ok withdrawal-amount))))
)

;; Execute yield harvest
(define-public (execute-harvest (amount uint) (recipient principal) (strategy-contract principal))
  (let ((fee (calculate-performance-fee amount))
        (available-liquidity (get-vault-balance)))
    (if (or (not (var-get vault-active)) 
            (var-get harvest-in-progress)
            (is-eq amount u0)
            (> amount available-liquidity))
        (if (not (var-get vault-active)) 
            ERR-VAULT-OFFLINE
            (if (var-get harvest-in-progress)
                ERR-VAULT-LOCKED
                (if (is-eq amount u0)
                    ERR-INVALID-DEPOSIT
                    ERR-VAULT-EMPTY)))
        (begin
          ;; Set harvest guard
          (var-set harvest-in-progress true)
          
          ;; Transfer harvest amount to recipient
          (try! (as-contract (stx-transfer? amount tx-sender recipient)))
          
          ;; Check if harvest + fee is returned
          (let ((balance-after (get-vault-balance))
                (expected-balance (+ available-liquidity fee)))
            (if (< balance-after expected-balance)
                (begin
                  ;; Reset harvest guard on failure
                  (var-set harvest-in-progress false)
                  ERR-HARVEST-FAILED)
                (begin
                  ;; Update rewards collected
                  (var-set harvested-rewards (+ (var-get harvested-rewards) fee))
                  ;; Reset harvest guard
                  (var-set harvest-in-progress false)
                  ;; Increment harvest ID
                  (var-set last-harvest-id (+ (var-get last-harvest-id) u1))
                  (ok true)))))))
)

;; Return harvest proceeds
(define-public (return-harvest-proceeds (amount uint))
  (let ((fee (calculate-performance-fee amount))
        (total-return (+ amount fee)))
    (stx-transfer? total-return tx-sender (as-contract tx-sender)))
)

;; Administrative functions

;; Toggle vault status (master only)
(define-public (set-vault-status (active bool))
  (if (is-eq tx-sender VAULT-MASTER)
      (begin
        (var-set vault-active active)
        (ok true))
      ERR-MASTER-ONLY)
)

;; Withdraw rewards (master only)
(define-public (withdraw-rewards (amount uint))
  (if (is-eq tx-sender VAULT-MASTER)
      (let ((available-rewards (var-get harvested-rewards)))
        (if (> amount available-rewards)
            ERR-INSUFFICIENT-REWARDS
            (begin
              (try! (as-contract (stx-transfer? amount tx-sender VAULT-MASTER)))
              (var-set harvested-rewards (- available-rewards amount))
              (ok true))))
      ERR-MASTER-ONLY)
)

;; Emergency vault drain (master only)
(define-public (emergency-vault-drain (amount uint))
  (if (is-eq tx-sender VAULT-MASTER)
      (as-contract (stx-transfer? amount tx-sender VAULT-MASTER))
      ERR-MASTER-ONLY)
)