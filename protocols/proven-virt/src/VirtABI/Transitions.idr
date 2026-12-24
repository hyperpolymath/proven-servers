-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- Which operations the virtual machine server allows in which state, written down from the table
-- in the Zig code. tools/check-transitions.sh asks the compiled code about every state and
-- operation, so neither side can change alone.

module VirtABI.Transitions

import Virt.Types

%default total

||| The operation is allowed in the state.
public export
data Allowed : VMState -> Operation -> Type where
  StartNew        : Allowed Creating Start
  StartStopped    : Allowed Stopped Start
  StopRunning     : Allowed Running Stop
  RestartRunning  : Allowed Running Restart
  PauseRunning    : Allowed Running Pause
  ResumePaused    : Allowed Paused Resume
  SuspendRunning  : Allowed Running Suspend
  MigrateRunning  : Allowed Running Migrate
  SnapshotRunning : Allowed Running Snapshot
  SnapshotPaused  : Allowed Paused Snapshot
  SnapshotStopped : Allowed Stopped Snapshot
  CloneStopped    : Allowed Stopped Clone
  DeleteStopped   : Allowed Stopped Delete
  DeleteCrashed   : Allowed Crashed Delete

||| Only a machine that has stopped or crashed can be deleted.
public export
deleteNeedsStop : Allowed s Delete -> Either (s = Stopped) (s = Crashed)
deleteNeedsStop DeleteStopped = Left Refl
deleteNeedsStop DeleteCrashed = Right Refl

||| A suspended machine has no operation left: `Resume` works only for a
||| paused one. This is what the table says today, not what one would want.
public export
suspendedIsStuck : Allowed Suspended op -> Void
suspendedIsStuck StartNew impossible
