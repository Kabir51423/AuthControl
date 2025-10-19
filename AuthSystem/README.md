# CredGuard - Credential Management System

## Overview

CredGuard is a decentralized credential verification solution built on the Stacks blockchain. It provides a robust framework for managing digital credentials, verifying credentials, and controlling access through a hierarchical authorization system. The system enables credential holders to manage their portfolios and grant selective access to verifiers at different authorization levels.

## Features

- Portfolio Management: Create and manage credential portfolios with unique identifiers
- Credential Issuance: Issue credentials within portfolios with proof verification and clearance levels
- Credential Verification: Verify credentials and track verification history
- Authorization Control: Implement role-based access control with three permission levels
- Portfolio Sealing: Lock portfolios to prevent modifications when needed
- Credential Revocation: Remove credentials from portfolios when necessary
- Holdership Transfer: Transfer portfolio ownership between principals
- Emergency Halt: System operator can halt operations in critical situations

## Authorization Levels

The system implements three hierarchical authorization levels:

- Level 1 (Observer): Read-only access to view credential information
- Level 2 (Validator): Permission to issue and update credentials
- Level 3 (Controller): Full control including credential revocation and portfolio sealing

## Core Concepts

### Portfolios

A portfolio is a container for credentials owned by a principal. Each portfolio has:
- Unique portfolio ID
- Owner (holder)
- Label for identification
- Initialization block height
- Seal status (locked or unlocked)
- Verification count tracking

### Credentials

Credentials are stored within portfolios and contain:
- Credential ID for identification
- Credential proof (32-byte buffer for cryptographic verification)
- Associated notes (up to 256 characters)
- Issuance block height
- Last verification block height
- Clearance level (0-3 rating)

### Authorizations

Authorizations grant specific principals access to portfolios at defined permission levels. Each authorization record tracks:
- Authorization level granted
- Approval timestamp
- Principal who approved the authorization

## Public Functions

### initialize-portfolio(label)

Creates a new credential portfolio for the caller.

Parameters:
- label: ASCII string (max 64 characters) naming the portfolio

Returns: Portfolio ID (uint) on success

### issue-credential(portfolio-id, credential-id, credential-proof, notes, clearance-level)

Issues a new credential within a portfolio. Requires LEVEL_VALIDATOR authorization.

Parameters:
- portfolio-id: Target portfolio ID
- credential-id: ASCII string (max 32 characters) identifying the credential
- credential-proof: 32-byte buffer containing the credential proof
- notes: ASCII string (max 256 characters) with credential notes
- clearance-level: Integer 0-3 indicating clearance level

Returns: Boolean true on success

### verify-credential(portfolio-id, credential-id)

Verifies a credential and updates its last verification timestamp. Requires LEVEL_OBSERVER authorization.

Parameters:
- portfolio-id: Target portfolio ID
- credential-id: Credential identifier

Returns: Credential record on success

### update-credential-notes(portfolio-id, credential-id, updated-notes)

Updates the notes associated with a credential. Requires LEVEL_VALIDATOR authorization.

Parameters:
- portfolio-id: Target portfolio ID
- credential-id: Credential identifier
- updated-notes: New notes content

Returns: Boolean true on success

### revoke-credential(portfolio-id, credential-id)

Removes a credential from a portfolio. Requires LEVEL_CONTROLLER authorization.

Parameters:
- portfolio-id: Target portfolio ID
- credential-id: Credential identifier

Returns: Boolean true on success

### approve-authorization(portfolio-id, verifier, authorization-level)

Grants a principal access to a portfolio at a specified level. Only the portfolio holder can approve authorizations.

Parameters:
- portfolio-id: Target portfolio ID
- verifier: Principal to authorize
- authorization-level: Integer 1-3 specifying access level

Returns: Boolean true on success

### withdraw-authorization(portfolio-id, verifier)

Revokes a principal's authorization to access a portfolio. Only the portfolio holder can withdraw authorizations.

Parameters:
- portfolio-id: Target portfolio ID
- verifier: Principal whose authorization is being withdrawn

Returns: Boolean true on success

### set-portfolio-seal(portfolio-id, sealed)

Locks or unlocks a portfolio, preventing or allowing modifications. Requires LEVEL_CONTROLLER authorization.

Parameters:
- portfolio-id: Target portfolio ID
- sealed: Boolean true to lock, false to unlock

Returns: Boolean true on success

### transfer-holdership(portfolio-id, new-holder)

Transfers ownership of a portfolio to another principal. Only the current holder can transfer.

Parameters:
- portfolio-id: Target portfolio ID
- new-holder: Principal to receive ownership

Returns: Boolean true on success

### emergency-halt(halted)

Halts or resumes all system operations. Only the system operator can call this function.

Parameters:
- halted: Boolean true to halt, false to resume

Returns: Boolean true on success

## Read-Only Functions

### get-portfolio-info(portfolio-id)

Retrieves complete information about a portfolio.

### get-portfolio-authorization(portfolio-id, verifier)

Retrieves authorization details for a specific principal and portfolio.

### get-holder-portfolios(holder)

Retrieves the list of all portfolios owned by a principal.

### credential-exists(portfolio-id, credential-id)

Checks whether a specific credential exists in a portfolio.

### get-next-portfolio-id()

Returns the ID that will be assigned to the next created portfolio.

### is-system-halted()

Checks whether the system is currently halted.

## Error Codes

- ERR_FORBIDDEN (u300): System operator validation failed
- ERR_CREDENTIAL_MISSING (u301): Referenced credential does not exist
- ERR_CREDENTIAL_DUPLICATE (u302): Credential already exists in portfolio
- ERR_INVALID_DATA (u303): Invalid data provided (empty strings, invalid clearance levels)
- ERR_PORTFOLIO_MISSING (u304): Referenced portfolio does not exist
- ERR_PERMISSION_DENIED (u305): Caller lacks required authorization level
- ERR_PORTFOLIO_SEALED (u306): Portfolio is locked and modifications not permitted
- ERR_INVALID_PROOF (u307): Credential proof is empty or invalid

## Data Validation

All untrusted input is validated before use:
- Credential IDs and labels must have non-zero length
- Credential proofs must contain data (non-empty buffers)
- Clearance levels must be within range 0-3
- Verifiers must be different from the caller
- Authorization levels must not exceed LEVEL_CONTROLLER

## Security Considerations

- The system operator address is set at contract deployment and controls emergency halt functionality
- Portfolio holders have exclusive control over their portfolios and authorizations
- Authorization checks are enforced on all credential operations
- Sealed portfolios cannot be modified regardless of authorization level
- The emergency halt function can suspend all operations system-wide

## Contract Deployment

CredGuard is deployed as a Clarity smart contract on the Stacks blockchain. The contract uses maps for persistent storage of portfolios, credentials, authorizations, and holder relationships. All operations are atomic and follow Clarity's deterministic execution model.

## Usage Example

A typical workflow involves:

1. Holder creates a portfolio using initialize-portfolio
2. Holder grants authorization to validators using approve-authorization
3. Validator issues credentials using issue-credential
4. Observer verifies credentials using verify-credential
5. Holder can revoke access or modify credentials as needed
6. Holder can seal portfolio when no longer accepting changes