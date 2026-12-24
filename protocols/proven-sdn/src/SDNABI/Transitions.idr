-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the sdn server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module SDNABI.Transitions

%default total

||| Where the server is in its work.
public export
data ControllerState : Type where
  Idle : ControllerState
  Connected : ControllerState
  FeaturesWait : ControllerState
  Ready : ControllerState
  Operating : ControllerState
  Disconnecting : ControllerState

||| The number that stands for a ControllerState across the C interface.
public export
controllerStateToTag : ControllerState -> Bits8
controllerStateToTag Idle = 0
controllerStateToTag Connected = 1
controllerStateToTag FeaturesWait = 2
controllerStateToTag Ready = 3
controllerStateToTag Operating = 4
controllerStateToTag Disconnecting = 5

||| Read the number back; an unknown one gives Nothing.
public export
tagToControllerState : Bits8 -> Maybe ControllerState
tagToControllerState 0 = Just Idle
tagToControllerState 1 = Just Connected
tagToControllerState 2 = Just FeaturesWait
tagToControllerState 3 = Just Ready
tagToControllerState 4 = Just Operating
tagToControllerState 5 = Just Disconnecting
tagToControllerState _ = Nothing

||| Reading back an encoded ControllerState gives the one you started with.
public export
controllerStateRoundtrip : (x : ControllerState) -> tagToControllerState (controllerStateToTag x) = Just x
controllerStateRoundtrip Idle = Refl
controllerStateRoundtrip Connected = Refl
controllerStateRoundtrip FeaturesWait = Refl
controllerStateRoundtrip Ready = Refl
controllerStateRoundtrip Operating = Refl
controllerStateRoundtrip Disconnecting = Refl

||| The state changes that the server allows.
public export
data ValidControllerTransition : ControllerState -> ControllerState -> Type where
  ||| From Idle to Connected.
  IdleToConnected : ValidControllerTransition Idle Connected
  ||| From Connected to FeaturesWait.
  ConnectedToFeaturesWait : ValidControllerTransition Connected FeaturesWait
  ||| From Connected to Disconnecting.
  ConnectedToDisconnecting : ValidControllerTransition Connected Disconnecting
  ||| From FeaturesWait to Ready.
  FeaturesWaitToReady : ValidControllerTransition FeaturesWait Ready
  ||| From FeaturesWait to Disconnecting.
  FeaturesWaitToDisconnecting : ValidControllerTransition FeaturesWait Disconnecting
  ||| From Ready to Operating.
  ReadyToOperating : ValidControllerTransition Ready Operating
  ||| From Ready to Disconnecting.
  ReadyToDisconnecting : ValidControllerTransition Ready Disconnecting
  ||| From Operating to Ready: all flows removed.
  OperatingToReady : ValidControllerTransition Operating Ready
  ||| From Operating to Disconnecting.
  OperatingToDisconnecting : ValidControllerTransition Operating Disconnecting
  ||| From Disconnecting to Idle.
  DisconnectingToIdle : ValidControllerTransition Disconnecting Idle

||| A run of the server: one allowed change after another.
public export
data Run : ControllerState -> ControllerState -> Type where
  Done : Run s s
  (::) : ValidControllerTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : ControllerState) -> Run Idle s
reached Idle = Done
reached Connected = IdleToConnected :: Done
reached FeaturesWait = IdleToConnected :: ConnectedToFeaturesWait :: Done
reached Ready = IdleToConnected :: ConnectedToFeaturesWait :: FeaturesWaitToReady :: Done
reached Operating = IdleToConnected :: ConnectedToFeaturesWait :: FeaturesWaitToReady :: ReadyToOperating :: Done
reached Disconnecting = IdleToConnected :: ConnectedToDisconnecting :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : ControllerState) -> (t : ControllerState ** ValidControllerTransition s t)
neverStuck Idle = (_ ** IdleToConnected)
neverStuck Connected = (_ ** ConnectedToFeaturesWait)
neverStuck FeaturesWait = (_ ** FeaturesWaitToReady)
neverStuck Ready = (_ ** ReadyToOperating)
neverStuck Operating = (_ ** OperatingToReady)
neverStuck Disconnecting = (_ ** DisconnectingToIdle)
