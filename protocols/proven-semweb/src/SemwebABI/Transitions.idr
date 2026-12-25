-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the semweb server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module SemwebABI.Transitions

%default total

||| Where the server is in its work.
public export
data StoreState : Type where
  Idle : StoreState
  Ready : StoreState
  Serving : StoreState
  Disconnecting : StoreState
  Destroyed : StoreState

||| The number that stands for a StoreState across the C interface.
public export
storeStateToTag : StoreState -> Bits8
storeStateToTag Idle = 0
storeStateToTag Ready = 1
storeStateToTag Serving = 2
storeStateToTag Disconnecting = 3
storeStateToTag Destroyed = 4

||| Read the number back; an unknown one gives Nothing.
public export
tagToStoreState : Bits8 -> Maybe StoreState
tagToStoreState 0 = Just Idle
tagToStoreState 1 = Just Ready
tagToStoreState 2 = Just Serving
tagToStoreState 3 = Just Disconnecting
tagToStoreState 4 = Just Destroyed
tagToStoreState _ = Nothing

||| Reading back an encoded StoreState gives the one you started with.
public export
storeStateRoundtrip : (x : StoreState) -> tagToStoreState (storeStateToTag x) = Just x
storeStateRoundtrip Idle = Refl
storeStateRoundtrip Ready = Refl
storeStateRoundtrip Serving = Refl
storeStateRoundtrip Disconnecting = Refl
storeStateRoundtrip Destroyed = Refl

||| The state changes that the server allows.
public export
data ValidStoreTransition : StoreState -> StoreState -> Type where
  ||| From Idle to Ready.
  IdleToReady : ValidStoreTransition Idle Ready
  ||| From Ready to Serving.
  ReadyToServing : ValidStoreTransition Ready Serving
  ||| From Ready to Disconnecting.
  ReadyToDisconnecting : ValidStoreTransition Ready Disconnecting
  ||| From Serving to Ready: all triples removed.
  ServingToReady : ValidStoreTransition Serving Ready
  ||| From Serving to Disconnecting.
  ServingToDisconnecting : ValidStoreTransition Serving Disconnecting
  ||| From Disconnecting to Destroyed.
  DisconnectingToDestroyed : ValidStoreTransition Disconnecting Destroyed

||| A run of the server: one allowed change after another.
public export
data Run : StoreState -> StoreState -> Type where
  Done : Run s s
  (::) : ValidStoreTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : StoreState) -> Run Idle s
reached Idle = Done
reached Ready = IdleToReady :: Done
reached Serving = IdleToReady :: ReadyToServing :: Done
reached Disconnecting = IdleToReady :: ReadyToDisconnecting :: Done
reached Destroyed = IdleToReady :: ReadyToDisconnecting :: DisconnectingToDestroyed :: Done

||| Destroyed is final: no change leads out of it.
public export
destroyedIsFinal : ValidStoreTransition Destroyed s -> Void
destroyedIsFinal IdleToReady impossible
