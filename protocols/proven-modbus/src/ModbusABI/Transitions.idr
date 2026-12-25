-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the modbus server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module ModbusABI.Transitions

import ModbusABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidGatewayTransition : GatewayState -> GatewayState -> Type where
  ||| From Idle to Listening.
  IdleToListening : ValidGatewayTransition GSIdle GSListening
  ||| From Listening to Processing.
  ListeningToProcessing : ValidGatewayTransition GSListening GSProcessing
  ||| From Listening to Error.
  ListeningToError : ValidGatewayTransition GSListening GSError
  ||| From Listening to Stopping.
  ListeningToStopping : ValidGatewayTransition GSListening GSStopping
  ||| From Processing to Listening.
  ProcessingToListening : ValidGatewayTransition GSProcessing GSListening
  ||| Stays in Processing.
  StayProcessing : ValidGatewayTransition GSProcessing GSProcessing
  ||| From Processing to Error.
  ProcessingToError : ValidGatewayTransition GSProcessing GSError
  ||| From Processing to Stopping.
  ProcessingToStopping : ValidGatewayTransition GSProcessing GSStopping
  ||| From Error to Listening: recover.
  ErrorToListening : ValidGatewayTransition GSError GSListening
  ||| From Error to Stopping.
  ErrorToStopping : ValidGatewayTransition GSError GSStopping
  ||| From Stopping to Idle.
  StoppingToIdle : ValidGatewayTransition GSStopping GSIdle

||| A run of the server: one allowed change after another.
public export
data Run : GatewayState -> GatewayState -> Type where
  Done : Run s s
  (::) : ValidGatewayTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : GatewayState) -> Run GSIdle s
reached GSIdle = Done
reached GSListening = IdleToListening :: Done
reached GSProcessing = IdleToListening :: ListeningToProcessing :: Done
reached GSError = IdleToListening :: ListeningToError :: Done
reached GSStopping = IdleToListening :: ListeningToStopping :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : GatewayState) -> (t : GatewayState ** ValidGatewayTransition s t)
neverStuck GSIdle = (_ ** IdleToListening)
neverStuck GSListening = (_ ** ListeningToProcessing)
neverStuck GSProcessing = (_ ** ProcessingToListening)
neverStuck GSError = (_ ** ErrorToListening)
neverStuck GSStopping = (_ ** StoppingToIdle)
