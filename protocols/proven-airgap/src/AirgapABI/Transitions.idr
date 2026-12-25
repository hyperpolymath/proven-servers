-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the airgap server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module AirgapABI.Transitions

import Airgap.Types

%default total

||| The state changes that the server allows.
public export
data ValidTransferTransition : TransferState -> TransferState -> Type where
  ||| From Pending to Scanning.
  PendingToScanning : ValidTransferTransition Pending Scanning
  ||| From Scanning to Approved.
  ScanningToApproved : ValidTransferTransition Scanning Approved
  ||| From Scanning to Rejected.
  ScanningToRejected : ValidTransferTransition Scanning Rejected
  ||| From Approved to InProgress.
  ApprovedToInProgress : ValidTransferTransition Approved InProgress
  ||| From InProgress to Complete.
  InProgressToComplete : ValidTransferTransition InProgress Complete
  ||| From InProgress to Failed.
  InProgressToFailed : ValidTransferTransition InProgress Failed

||| A run of the server: one allowed change after another.
public export
data Run : TransferState -> TransferState -> Type where
  Done : Run s s
  (::) : ValidTransferTransition a b -> Run b c -> Run a c

||| Every state can be reached from Pending.
public export
reached : (s : TransferState) -> Run Pending s
reached Pending = Done
reached Scanning = PendingToScanning :: Done
reached Approved = PendingToScanning :: ScanningToApproved :: Done
reached Rejected = PendingToScanning :: ScanningToRejected :: Done
reached InProgress = PendingToScanning :: ScanningToApproved :: ApprovedToInProgress :: Done
reached Complete = PendingToScanning :: ScanningToApproved :: ApprovedToInProgress :: InProgressToComplete :: Done
reached Failed = PendingToScanning :: ScanningToApproved :: ApprovedToInProgress :: InProgressToFailed :: Done

||| Rejected is final: no change leads out of it.
public export
rejectedIsFinal : ValidTransferTransition Rejected s -> Void
rejectedIsFinal PendingToScanning impossible

||| Complete is final: no change leads out of it.
public export
completeIsFinal : ValidTransferTransition Complete s -> Void
completeIsFinal PendingToScanning impossible

||| Failed is final: no change leads out of it.
public export
failedIsFinal : ValidTransferTransition Failed s -> Void
failedIsFinal PendingToScanning impossible
