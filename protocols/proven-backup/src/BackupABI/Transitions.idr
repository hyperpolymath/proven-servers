-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the backup server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module BackupABI.Transitions

import Backup.Types

%default total

||| The state changes that the server allows.
public export
data ValidBackupTransition : BackupState -> BackupState -> Type where
  ||| From Idle to Running.
  IdleToRunning : ValidBackupTransition Idle Running
  ||| From Running to Verifying.
  RunningToVerifying : ValidBackupTransition Running Verifying
  ||| From Running to Failed.
  RunningToFailed : ValidBackupTransition Running Failed
  ||| From Running to Cancelled.
  RunningToCancelled : ValidBackupTransition Running Cancelled
  ||| From Verifying to Complete.
  VerifyingToComplete : ValidBackupTransition Verifying Complete
  ||| From Verifying to Failed.
  VerifyingToFailed : ValidBackupTransition Verifying Failed
  ||| From Complete to Idle: reset.
  CompleteToIdle : ValidBackupTransition Complete Idle
  ||| From Failed to Idle: reset.
  FailedToIdle : ValidBackupTransition Failed Idle
  ||| From Cancelled to Idle: reset.
  CancelledToIdle : ValidBackupTransition Cancelled Idle

||| A run of the server: one allowed change after another.
public export
data Run : BackupState -> BackupState -> Type where
  Done : Run s s
  (::) : ValidBackupTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : BackupState) -> Run Idle s
reached Idle = Done
reached Running = IdleToRunning :: Done
reached Verifying = IdleToRunning :: RunningToVerifying :: Done
reached Complete = IdleToRunning :: RunningToVerifying :: VerifyingToComplete :: Done
reached Failed = IdleToRunning :: RunningToFailed :: Done
reached Cancelled = IdleToRunning :: RunningToCancelled :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : BackupState) -> (t : BackupState ** ValidBackupTransition s t)
neverStuck Idle = (_ ** IdleToRunning)
neverStuck Running = (_ ** RunningToVerifying)
neverStuck Verifying = (_ ** VerifyingToComplete)
neverStuck Complete = (_ ** CompleteToIdle)
neverStuck Failed = (_ ** FailedToIdle)
neverStuck Cancelled = (_ ** CancelledToIdle)
