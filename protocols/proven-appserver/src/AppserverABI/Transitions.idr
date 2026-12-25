-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the appserver server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module AppserverABI.Transitions

import Appserver.Types

%default total

||| The state changes that the server allows.
public export
data ValidLifecycleTransition : LifecycleState -> LifecycleState -> Type where
  ||| From Initializing to Starting.
  InitializingToStarting : ValidLifecycleTransition Initializing Starting
  ||| From Starting to Running.
  StartingToRunning : ValidLifecycleTransition Starting Running
  ||| From Running to Draining.
  RunningToDraining : ValidLifecycleTransition Running Draining
  ||| From Draining to Stopping.
  DrainingToStopping : ValidLifecycleTransition Draining Stopping
  ||| From Stopping to Stopped.
  StoppingToStopped : ValidLifecycleTransition Stopping Stopped

||| A run of the server: one allowed change after another.
public export
data Run : LifecycleState -> LifecycleState -> Type where
  Done : Run s s
  (::) : ValidLifecycleTransition a b -> Run b c -> Run a c

||| Every state can be reached from Initializing.
public export
reached : (s : LifecycleState) -> Run Initializing s
reached Initializing = Done
reached Starting = InitializingToStarting :: Done
reached Running = InitializingToStarting :: StartingToRunning :: Done
reached Draining = InitializingToStarting :: StartingToRunning :: RunningToDraining :: Done
reached Stopping = InitializingToStarting :: StartingToRunning :: RunningToDraining :: DrainingToStopping :: Done
reached Stopped = InitializingToStarting :: StartingToRunning :: RunningToDraining :: DrainingToStopping :: StoppingToStopped :: Done

||| Stopped is final: no change leads out of it.
public export
stoppedIsFinal : ValidLifecycleTransition Stopped s -> Void
stoppedIsFinal InitializingToStarting impossible
