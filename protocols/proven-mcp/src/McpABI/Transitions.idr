-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the mcp server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module McpABI.Transitions

import McpABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidSessionTransition : SessionState -> SessionState -> Type where
  ||| From Idle to Connecting.
  IdleToConnecting : ValidSessionTransition SSIdle SSConnecting
  ||| From Connecting to Ready.
  ConnectingToReady : ValidSessionTransition SSConnecting SSReady
  ||| From Connecting to Disconnecting.
  ConnectingToDisconnecting : ValidSessionTransition SSConnecting SSDisconnecting
  ||| From Ready to Processing.
  ReadyToProcessing : ValidSessionTransition SSReady SSProcessing
  ||| From Ready to Disconnecting.
  ReadyToDisconnecting : ValidSessionTransition SSReady SSDisconnecting
  ||| From Processing to Ready.
  ProcessingToReady : ValidSessionTransition SSProcessing SSReady
  ||| Stays in Processing.
  StayProcessing : ValidSessionTransition SSProcessing SSProcessing
  ||| From Processing to Disconnecting.
  ProcessingToDisconnecting : ValidSessionTransition SSProcessing SSDisconnecting
  ||| From Disconnecting to Idle.
  DisconnectingToIdle : ValidSessionTransition SSDisconnecting SSIdle

||| A run of the server: one allowed change after another.
public export
data Run : SessionState -> SessionState -> Type where
  Done : Run s s
  (::) : ValidSessionTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : SessionState) -> Run SSIdle s
reached SSIdle = Done
reached SSConnecting = IdleToConnecting :: Done
reached SSReady = IdleToConnecting :: ConnectingToReady :: Done
reached SSProcessing = IdleToConnecting :: ConnectingToReady :: ReadyToProcessing :: Done
reached SSDisconnecting = IdleToConnecting :: ConnectingToDisconnecting :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : SessionState) -> (t : SessionState ** ValidSessionTransition s t)
neverStuck SSIdle = (_ ** IdleToConnecting)
neverStuck SSConnecting = (_ ** ConnectingToReady)
neverStuck SSReady = (_ ** ReadyToProcessing)
neverStuck SSProcessing = (_ ** ProcessingToReady)
neverStuck SSDisconnecting = (_ ** DisconnectingToIdle)
