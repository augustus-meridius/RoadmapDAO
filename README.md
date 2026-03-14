# RoadmapDAO

**Version:** 1.0.0

A community-driven roadmap prioritization DAO built on the Stacks blockchain using Clarity smart contracts. RoadmapDAO captures user feedback loops and translates community input into prioritized development sprints.

## Overview

RoadmapDAO provides a decentralized governance framework where community members can submit feature proposals, vote on priorities, and organize approved work into development sprints. The contract implements a full feedback-to-delivery pipeline: members submit proposals, the community votes to surface the highest-priority items, and administrators organize approved proposals into time-boxed sprints for execution.

## Features

- **Open Membership** -- Any Stacks address can join the DAO and participate in governance.
- **Proposal Submission** -- Members submit feedback proposals with a title, description, and category.
- **Community Voting** -- Members upvote or downvote proposals. Double-voting is prevented on-chain.
- **Auto-Approval** -- Proposals that reach the net vote threshold (10) and meet quorum are automatically approved.
- **Admin Override** -- The contract owner can manually approve or reject proposals.
- **Sprint Management** -- Approved proposals are organized into sprints (max 10 items per sprint) with a planning, active, and completed lifecycle.
- **Configurable Quorum** -- The vote quorum threshold is adjustable by the admin.

## Architecture

### Proposal Lifecycle

```
OPEN --> APPROVED --> IN_SPRINT --> COMPLETED
  |
  +--> REJECTED
```

### Sprint Lifecycle

```
PLANNING --> ACTIVE --> COMPLETED
```

### Constants

| Name | Value | Description |
|------|-------|-------------|
| `APPROVAL_THRESHOLD` | `u10` | Minimum net votes (for minus against) for auto-approval |
| `MAX_SPRINT_ITEMS` | `u10` | Maximum number of proposals per sprint |
| `STATUS_OPEN` | `u0` | Proposal is open for voting |
| `STATUS_APPROVED` | `u1` | Proposal has been approved |
| `STATUS_REJECTED` | `u2` | Proposal has been rejected |
| `STATUS_IN_SPRINT` | `u3` | Proposal is assigned to a sprint |
| `STATUS_COMPLETED` | `u4` | Proposal work is finished |
| `SPRINT_PLANNING` | `u0` | Sprint is in planning phase |
| `SPRINT_ACTIVE` | `u1` | Sprint is actively being worked |
| `SPRINT_COMPLETED` | `u2` | Sprint is finished |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| `u100` | `ERR_NOT_AUTHORIZED` | Caller is not the contract owner |
| `u101` | `ERR_ALREADY_VOTED` | Caller has already voted on this proposal |
| `u102` | `ERR_PROPOSAL_NOT_FOUND` | Proposal ID does not exist |
| `u103` | `ERR_SPRINT_NOT_FOUND` | Sprint ID does not exist |
| `u104` | `ERR_INVALID_STATUS` | Entity is not in the required status for this operation |
| `u105` | `ERR_SPRINT_LOCKED` | Sprint is not in PLANNING status |
| `u106` | `ERR_PROPOSAL_NOT_APPROVED` | Proposal must be approved before adding to a sprint |
| `u107` | `ERR_ALREADY_MEMBER` | Address is already a DAO member |
| `u108` | `ERR_NOT_MEMBER` | Address is not a DAO member |
| `u109` | `ERR_INVALID_INPUT` | Input validation failed (empty string, zero value) |
| `u110` | `ERR_SPRINT_FULL` | Sprint has reached the maximum number of items |

## Contract Functions

### Membership

#### `join-dao`

```
(define-public (join-dao))
```

Allows any Stacks address to join the DAO. Each member starts with a reputation of `u1`. Fails if the caller is already a member.

**Returns:** `(ok uint)` -- the updated member count.

---

### Proposals (Feedback Loop)

#### `submit-proposal`

```
(define-public (submit-proposal
    (title (string-ascii 80))
    (description (string-ascii 256))
    (category (string-ascii 40))
))
```

Submit a new feedback proposal to the DAO. The caller must be a member. The title must be non-empty. The proposal is created with `STATUS_OPEN` and zero votes.

| Parameter | Type | Description |
|-----------|------|-------------|
| `title` | `string-ascii 80` | Short title for the proposal |
| `description` | `string-ascii 256` | Detailed description of the feedback or feature request |
| `category` | `string-ascii 40` | Category label (e.g., "frontend", "protocol", "docs") |

**Returns:** `(ok uint)` -- the new proposal ID.

---

#### `vote-on-proposal`

```
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
```

Cast a vote on an open proposal. Each member may vote once per proposal. If the total votes meet quorum and the net votes (for minus against) reach the approval threshold, the proposal is automatically approved.

| Parameter | Type | Description |
|-----------|------|-------------|
| `proposal-id` | `uint` | ID of the proposal to vote on |
| `vote-for` | `bool` | `true` to upvote, `false` to downvote |

**Returns:** `(ok bool)`

---

#### `set-proposal-status`

```
(define-public (set-proposal-status (proposal-id uint) (new-status uint))
```

**Admin only.** Manually approve or reject an open proposal. Only `STATUS_APPROVED` (`u1`) and `STATUS_REJECTED` (`u2`) are valid target statuses. The proposal must currently be in `STATUS_OPEN`.

| Parameter | Type | Description |
|-----------|------|-------------|
| `proposal-id` | `uint` | ID of the proposal |
| `new-status` | `uint` | `u1` for approved, `u2` for rejected |

**Returns:** `(ok bool)`

---

### Sprints (Prioritized Development)

#### `create-sprint`

```
(define-public (create-sprint (name (string-ascii 80)))
```

**Admin only.** Create a new sprint in `SPRINT_PLANNING` status. The name must be non-empty.

| Parameter | Type | Description |
|-----------|------|-------------|
| `name` | `string-ascii 80` | Human-readable sprint name |

**Returns:** `(ok uint)` -- the new sprint ID.

---

#### `add-to-sprint`

```
(define-public (add-to-sprint (sprint-id uint) (proposal-id uint))
```

**Admin only.** Add an approved proposal to a sprint that is in the planning phase. The sprint must not be full (max 10 items). The proposal status changes to `STATUS_IN_SPRINT`.

| Parameter | Type | Description |
|-----------|------|-------------|
| `sprint-id` | `uint` | ID of the target sprint |
| `proposal-id` | `uint` | ID of the approved proposal to add |

**Returns:** `(ok bool)`

---

#### `start-sprint`

```
(define-public (start-sprint (sprint-id uint))
```

**Admin only.** Transition a sprint from `SPRINT_PLANNING` to `SPRINT_ACTIVE`. Records the current block height as the start time.

| Parameter | Type | Description |
|-----------|------|-------------|
| `sprint-id` | `uint` | ID of the sprint to start |

**Returns:** `(ok bool)`

---

#### `complete-sprint`

```
(define-public (complete-sprint (sprint-id uint))
```

**Admin only.** Transition a sprint from `SPRINT_ACTIVE` to `SPRINT_COMPLETED`. Records the current block height as the completion time.

| Parameter | Type | Description |
|-----------|------|-------------|
| `sprint-id` | `uint` | ID of the sprint to complete |

**Returns:** `(ok bool)`

---

#### `complete-proposal`

```
(define-public (complete-proposal (proposal-id uint))
```

**Admin only.** Mark a proposal that is currently `STATUS_IN_SPRINT` as `STATUS_COMPLETED`.

| Parameter | Type | Description |
|-----------|------|-------------|
| `proposal-id` | `uint` | ID of the proposal to mark complete |

**Returns:** `(ok bool)`

---

### Governance

#### `set-vote-quorum`

```
(define-public (set-vote-quorum (new-quorum uint))
```

**Admin only.** Update the minimum number of total votes required before auto-approval logic is evaluated. Must be greater than zero.

| Parameter | Type | Description |
|-----------|------|-------------|
| `new-quorum` | `uint` | New quorum value |

**Returns:** `(ok bool)`

---

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-proposal` | `proposal-id: uint` | `(optional {...})` | Retrieve full proposal details by ID |
| `get-sprint` | `sprint-id: uint` | `(optional {...})` | Retrieve full sprint details by ID |
| `get-sprint-item` | `sprint-id: uint, index: uint` | `(optional {proposal-id: uint})` | Get the proposal ID at a given sprint slot |
| `get-member` | `who: principal` | `(optional {joined-at: uint, reputation: uint})` | Look up a member's record |
| `get-vote` | `proposal-id: uint, voter: principal` | `(optional {vote: bool})` | Check how a specific member voted on a proposal |
| `get-proposal-count` | -- | `uint` | Total number of proposals submitted |
| `get-sprint-count` | -- | `uint` | Total number of sprints created |
| `get-member-count` | -- | `uint` | Total number of DAO members |
| `get-vote-quorum` | -- | `uint` | Current vote quorum setting |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or later)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for mainnet/testnet deployment)

### Setup

1. Create a new Clarinet project:

```bash
clarinet new roadmap-dao
cd roadmap-dao
```

2. Create the contract file:

```bash
clarinet contract new roadmap-dao
```

3. Replace the contents of `contracts/roadmap-dao.clar` with the RoadmapDAO contract source code.

4. Update `Clarinet.toml` to confirm the contract is registered:

```toml
[contracts.roadmap-dao]
path = "contracts/roadmap-dao.clar"
clarity_version = 2
epoch = 2.5
```

### Running Tests

Write tests in the `tests/` directory using the Clarinet SDK with Vitest:

```bash
npm install
npm test
```

Example test structure (`tests/roadmap-dao.test.ts`):

```typescript
import { describe, it, expect } from "vitest";
import { Cl } from "@stacks/transactions";

describe("RoadmapDAO", () => {
  it("allows a user to join the DAO", () => {
    const { result } = simnet.callPublicFn(
      "roadmap-dao",
      "join-dao",
      [],
      simnet.getAccounts().get("wallet_1")!
    );
    expect(result).toBeOk(Cl.uint(1));
  });
});
```

### Console

Launch the Clarinet console for interactive testing:

```bash
clarinet console
```

Example session:

```clarity
>> (contract-call? .roadmap-dao join-dao)
(ok u1)

>> (contract-call? .roadmap-dao submit-proposal "Add dark mode" "Users want a dark mode toggle in settings" "frontend")
(ok u1)

>> (contract-call? .roadmap-dao vote-on-proposal u1 true)
(ok true)
```

## Deployment

### Testnet

1. Configure your deployment plan in `deployments/default.testnet-plan.yaml` or generate one:

```bash
clarinet deployments generate --testnet
```

2. Apply the deployment:

```bash
clarinet deployments apply --testnet
```

### Mainnet

1. Generate the mainnet deployment plan:

```bash
clarinet deployments generate --mainnet
```

2. Review the generated plan in `deployments/default.mainnet-plan.yaml` and confirm transaction costs.

3. Apply the deployment:

```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Verification

After deploying, verify the contract is live by calling a read-only function:

```bash
stacks-cli call_read_only_function \
  --contract-address <DEPLOYER_ADDRESS> \
  --contract-name roadmap-dao \
  --function-name get-member-count \
  --network testnet
```

## Usage Workflow

1. **Members join** the DAO by calling `join-dao`.
2. **Members submit proposals** describing features, bugs, or improvements via `submit-proposal`.
3. **Members vote** on open proposals using `vote-on-proposal`. Proposals that reach the approval threshold are auto-approved; the admin can also manually approve or reject.
4. **Admin creates sprints** using `create-sprint` to define a development cycle.
5. **Admin adds approved proposals** to a sprint with `add-to-sprint`, prioritizing the most impactful work.
6. **Admin starts the sprint** with `start-sprint` to signal active development.
7. **Admin marks proposals complete** with `complete-proposal` as work is delivered.
8. **Admin completes the sprint** with `complete-sprint` to close out the cycle.
9. The loop repeats: new feedback flows in, the community votes, and the next sprint is planned.

## License

This project is unlicensed. Specify a license before using in production.