-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the siem server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module SIEMABI.Transitions

%default total

||| Where the server is in its work.
public export
data EngineState : Type where
  Idle : EngineState
  Running : EngineState
  Paused : EngineState
  Disconnecting : EngineState
  Destroyed : EngineState

||| The number that stands for a EngineState across the C interface.
public export
engineStateToTag : EngineState -> Bits8
engineStateToTag Idle = 0
engineStateToTag Running = 1
engineStateToTag Paused = 2
engineStateToTag Disconnecting = 3
engineStateToTag Destroyed = 4

||| Read the number back; an unknown one gives Nothing.
public export
tagToEngineState : Bits8 -> Maybe EngineState
tagToEngineState 0 = Just Idle
tagToEngineState 1 = Just Running
tagToEngineState 2 = Just Paused
tagToEngineState 3 = Just Disconnecting
tagToEngineState 4 = Just Destroyed
tagToEngineState _ = Nothing

||| Reading back an encoded EngineState gives the one you started with.
public export
engineStateRoundtrip : (x : EngineState) -> tagToEngineState (engineStateToTag x) = Just x
engineStateRoundtrip Idle = Refl
engineStateRoundtrip Running = Refl
engineStateRoundtrip Paused = Refl
engineStateRoundtrip Disconnecting = Refl
engineStateRoundtrip Destroyed = Refl

||| The state changes that the server allows.
public export
data ValidEngineTransition : EngineState -> EngineState -> Type where
  ||| From Idle to Running.
  IdleToRunning : ValidEngineTransition Idle Running
  ||| From Idle to Disconnecting.
  IdleToDisconnecting : ValidEngineTransition Idle Disconnecting
  ||| From Running to Paused.
  RunningToPaused : ValidEngineTransition Running Paused
  ||| From Running to Disconnecting.
  RunningToDisconnecting : ValidEngineTransition Running Disconnecting
  ||| From Paused to Running.
  PausedToRunning : ValidEngineTransition Paused Running
  ||| From Paused to Disconnecting.
  PausedToDisconnecting : ValidEngineTransition Paused Disconnecting
  ||| From Disconnecting to Destroyed.
  DisconnectingToDestroyed : ValidEngineTransition Disconnecting Destroyed

||| A run of the server: one allowed change after another.
public export
data Run : EngineState -> EngineState -> Type where
  Done : Run s s
  (::) : ValidEngineTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : EngineState) -> Run Idle s
reached Idle = Done
reached Running = IdleToRunning :: Done
reached Paused = IdleToRunning :: RunningToPaused :: Done
reached Disconnecting = IdleToDisconnecting :: Done
reached Destroyed = IdleToDisconnecting :: DisconnectingToDestroyed :: Done

||| Destroyed is final: no change leads out of it.
public export
destroyedIsFinal : ValidEngineTransition Destroyed s -> Void
destroyedIsFinal IdleToRunning impossible
