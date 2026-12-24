-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the apiserver server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module ApiserverABI.Transitions

%default total

||| Where the server is in its work.
public export
data GatewayState : Type where
  Ready : GatewayState
  Serving : GatewayState
  Draining : GatewayState
  Stopped : GatewayState

||| The number that stands for a GatewayState across the C interface.
public export
gatewayStateToTag : GatewayState -> Bits8
gatewayStateToTag Ready = 0
gatewayStateToTag Serving = 1
gatewayStateToTag Draining = 2
gatewayStateToTag Stopped = 3

||| Read the number back; an unknown one gives Nothing.
public export
tagToGatewayState : Bits8 -> Maybe GatewayState
tagToGatewayState 0 = Just Ready
tagToGatewayState 1 = Just Serving
tagToGatewayState 2 = Just Draining
tagToGatewayState 3 = Just Stopped
tagToGatewayState _ = Nothing

||| Reading back an encoded GatewayState gives the one you started with.
public export
gatewayStateRoundtrip : (x : GatewayState) -> tagToGatewayState (gatewayStateToTag x) = Just x
gatewayStateRoundtrip Ready = Refl
gatewayStateRoundtrip Serving = Refl
gatewayStateRoundtrip Draining = Refl
gatewayStateRoundtrip Stopped = Refl

||| The state changes that the server allows.
public export
data ValidGatewayTransition : GatewayState -> GatewayState -> Type where
  ||| From Ready to Serving.
  ReadyToServing : ValidGatewayTransition Ready Serving
  ||| From Ready to Draining.
  ReadyToDraining : ValidGatewayTransition Ready Draining
  ||| From Serving to Ready: last route removed.
  ServingToReady : ValidGatewayTransition Serving Ready
  ||| Stays in Serving: add more routes.
  StayServing : ValidGatewayTransition Serving Serving
  ||| From Serving to Draining.
  ServingToDraining : ValidGatewayTransition Serving Draining
  ||| From Draining to Stopped.
  DrainingToStopped : ValidGatewayTransition Draining Stopped

||| A run of the server: one allowed change after another.
public export
data Run : GatewayState -> GatewayState -> Type where
  Done : Run s s
  (::) : ValidGatewayTransition a b -> Run b c -> Run a c

||| Every state can be reached from Ready.
public export
reached : (s : GatewayState) -> Run Ready s
reached Ready = Done
reached Serving = ReadyToServing :: Done
reached Draining = ReadyToDraining :: Done
reached Stopped = ReadyToDraining :: DrainingToStopped :: Done

||| Stopped is final: no change leads out of it.
public export
stoppedIsFinal : ValidGatewayTransition Stopped s -> Void
stoppedIsFinal ReadyToServing impossible
