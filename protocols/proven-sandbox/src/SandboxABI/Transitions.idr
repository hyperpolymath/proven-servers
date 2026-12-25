-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the sandbox server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module SandboxABI.Transitions

import Sandbox.Types

%default total

||| The state changes that the server allows.
public export
data ValidSandboxTransition : SandboxState -> SandboxState -> Type where
  ||| From Creating to Ready.
  CreatingToReady : ValidSandboxTransition Creating Ready
  ||| From Ready to Running.
  ReadyToRunning : ValidSandboxTransition Ready Running
  ||| From Running to Suspended.
  RunningToSuspended : ValidSandboxTransition Running Suspended
  ||| From Running to Terminated.
  RunningToTerminated : ValidSandboxTransition Running Terminated
  ||| From Suspended to Running.
  SuspendedToRunning : ValidSandboxTransition Suspended Running
  ||| From Suspended to Terminated.
  SuspendedToTerminated : ValidSandboxTransition Suspended Terminated
  ||| From Terminated to Destroyed.
  TerminatedToDestroyed : ValidSandboxTransition Terminated Destroyed

||| A run of the server: one allowed change after another.
public export
data Run : SandboxState -> SandboxState -> Type where
  Done : Run s s
  (::) : ValidSandboxTransition a b -> Run b c -> Run a c

||| Every state can be reached from Creating.
public export
reached : (s : SandboxState) -> Run Creating s
reached Creating = Done
reached Ready = CreatingToReady :: Done
reached Running = CreatingToReady :: ReadyToRunning :: Done
reached Suspended = CreatingToReady :: ReadyToRunning :: RunningToSuspended :: Done
reached Terminated = CreatingToReady :: ReadyToRunning :: RunningToTerminated :: Done
reached Destroyed = CreatingToReady :: ReadyToRunning :: RunningToTerminated :: TerminatedToDestroyed :: Done

||| Destroyed is final: no change leads out of it.
public export
destroyedIsFinal : ValidSandboxTransition Destroyed s -> Void
destroyedIsFinal CreatingToReady impossible
