# DeFi Vault Protocol

A decentralized yield farming vault with instant lending capabilities built on the Stacks blockchain. This protocol allows users to deposit STX tokens, earn yield through automated strategies, and provides instant harvest facilities for advanced users.

## 🌟 Features

- **Vault Deposits**: Users can deposit STX tokens to earn yield
- **Vault Tokens**: Proportional ownership tokens representing shares in the vault
- **Instant Harvest**: Flash loan-like mechanism for yield farming strategies
- **Performance Fees**: 0.05% fee on harvest operations
- **Reentrancy Protection**: Secure against malicious contract interactions
- **Emergency Controls**: Vault master can pause operations and perform emergency actions

## 📊 Contract Overview

### Constants
- **Performance Fee**: 5 basis points (0.05%)
- **Vault Master**: Contract deployer with administrative privileges
- **Error Codes**: 200-210 range for vault-specific errors

### Key Variables
- `vault-deposits`: Total STX deposited in the vault
- `harvested-rewards`: Total performance fees collected
- `vault-active`: Operational status of the vault
- `harvest-in-progress`: Reentrancy guard for harvest operations

## 🚀 Core Functions

### For Vault Depositors

#### `deposit-to-vault`
```clarity
(deposit-to-vault (amount uint))
```
Deposit STX tokens into the vault and receive vault tokens representing your proportional ownership.

**Parameters:**
- `amount`: Amount of STX to deposit

**Returns:** `(response bool uint)`

#### `withdraw-from-vault`
```clarity
(withdraw-from-vault (tokens uint))
```
Redeem vault tokens for proportional STX amount plus accumulated yield.

**Parameters:**
- `tokens`: Amount of vault tokens to redeem

**Returns:** `(response uint uint)`

### For Yield Strategies

#### `execute-harvest`
```clarity
(execute-harvest (amount uint) (recipient principal) (strategy-contract principal))
```
Execute an instant harvest operation. Borrowed funds must be returned with performance fee within the same transaction.

**Parameters:**
- `amount`: STX amount to borrow for harvest
- `recipient`: Address to receive the borrowed STX
- `strategy-contract`: Contract address for the yield strategy

**Returns:** `(response bool uint)`

#### `return-harvest-proceeds`
```clarity
(return-harvest-proceeds (amount uint))
```
Repay the harvest amount plus performance fee.

**Parameters:**
- `amount`: Original borrowed amount (fee calculated automatically)

**Returns:** `(response bool uint)`

### Read-Only Functions

#### `get-depositor-balance`
Get STX balance deposited by a specific user.

#### `get-depositor-tokens`
Get vault tokens held by a specific user.

#### `get-vault-deposits`
Get total STX deposits in the vault.

#### `get-harvested-rewards`
Get total performance fees collected.

#### `calculate-performance-fee`
Calculate performance fee for a given amount.

#### `get-vault-balance`
Get current STX balance in the vault contract.

#### `is-vault-active`
Check if vault operations are currently active.

## 🔐 Administrative Functions

### `set-vault-status`
```clarity
(set-vault-status (active bool))
```
Toggle vault operations (vault master only).

### `withdraw-rewards`
```clarity
(withdraw-rewards (amount uint))
```
Withdraw collected performance fees (vault master only).

### `emergency-vault-drain`
```clarity
(emergency-vault-drain (amount uint))
```
Emergency function to withdraw funds (vault master only).

## 💡 Usage Examples

### Basic Vault Interaction
```clarity
;; Deposit 1000 STX into vault
(contract-call? .defi-vault deposit-to-vault u1000000000) ;; 1000 STX in microSTX

;; Check vault tokens received
(contract-call? .defi-vault get-depositor-tokens tx-sender)

;; Withdraw using vault tokens
(contract-call? .defi-vault withdraw-from-vault u500000000) ;; Withdraw using tokens
```

### Yield Farming Strategy
```clarity
;; Execute harvest strategy
(contract-call? .defi-vault execute-harvest 
  u5000000000 ;; 5000 STX
  'SP2EXAMPLE...STRATEGY ;; Strategy contract
  'SP2EXAMPLE...STRATEGY)

;; Strategy contract must call return-harvest-proceeds with profit
(contract-call? .defi-vault return-harvest-proceeds u5000000000)
```

## ⚠️ Error Codes

| Code | Error | Description |
|------|-------|-------------|
| 200 | ERR-MASTER-ONLY | Only vault master can perform this action |
| 201 | ERR-VAULT-EMPTY | Insufficient liquidity in vault |
| 202 | ERR-HARVEST-FAILED | Harvest operation failed or wasn't repaid |
| 203 | ERR-INVALID-DEPOSIT | Invalid deposit amount (zero or negative) |
| 204 | ERR-STRATEGY-FAILED | Yield strategy execution failed |
| 205 | ERR-VAULT-LOCKED | Reentrancy protection triggered |
| 206 | ERR-INSUFFICIENT-TOKENS | User doesn't have enough vault tokens |
| 207 | ERR-VAULT-OFFLINE | Vault operations are paused |
| 208 | ERR-TOKEN-MATH-ERROR | Error in token calculation |
| 209 | ERR-INSUFFICIENT-REWARDS | Not enough rewards to withdraw |
| 210 | ERR-HARVEST-BLOCKED | Harvest operation blocked |

## 🔒 Security Features

1. **Reentrancy Protection**: `harvest-in-progress` flag prevents recursive calls
2. **Access Control**: Administrative functions restricted to vault master
3. **Pause Mechanism**: Vault can be paused in emergency situations
4. **Fee Validation**: Performance fees are calculated and verified
5. **Balance Checks**: All operations verify sufficient balances

## 🚨 Risk Considerations

- **Smart Contract Risk**: Code has not been audited
- **Yield Strategy Risk**: Harvest strategies may fail or lose funds
- **Centralization Risk**: Vault master has significant control
- **Liquidity Risk**: Large withdrawals may be delayed if vault funds are deployed
- **Performance Fee Risk**: 0.05% fee on all harvest operations
