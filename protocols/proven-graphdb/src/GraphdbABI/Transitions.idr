-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the graphdb server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module GraphdbABI.Transitions

import GraphdbABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidSessionTransition : SessionState -> SessionState -> Type where
  ||| From Idle to Connected.
  IdleToConnected : ValidSessionTransition GDBIdle GDBConnected
  ||| From Connected to Querying.
  ConnectedToQuerying : ValidSessionTransition GDBConnected GDBQuerying
  ||| From Connected to Traversing.
  ConnectedToTraversing : ValidSessionTransition GDBConnected GDBTraversing
  ||| From Connected to Disconnecting.
  ConnectedToDisconnecting : ValidSessionTransition GDBConnected GDBDisconnecting
  ||| From Querying to Connected.
  QueryingToConnected : ValidSessionTransition GDBQuerying GDBConnected
  ||| From Traversing to Connected.
  TraversingToConnected : ValidSessionTransition GDBTraversing GDBConnected
  ||| From Traversing to Disconnecting.
  TraversingToDisconnecting : ValidSessionTransition GDBTraversing GDBDisconnecting
  ||| From Disconnecting to Idle.
  DisconnectingToIdle : ValidSessionTransition GDBDisconnecting GDBIdle

||| A run of the server: one allowed change after another.
public export
data Run : SessionState -> SessionState -> Type where
  Done : Run s s
  (::) : ValidSessionTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : SessionState) -> Run GDBIdle s
reached GDBIdle = Done
reached GDBConnected = IdleToConnected :: Done
reached GDBQuerying = IdleToConnected :: ConnectedToQuerying :: Done
reached GDBTraversing = IdleToConnected :: ConnectedToTraversing :: Done
reached GDBDisconnecting = IdleToConnected :: ConnectedToDisconnecting :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : SessionState) -> (t : SessionState ** ValidSessionTransition s t)
neverStuck GDBIdle = (_ ** IdleToConnected)
neverStuck GDBConnected = (_ ** ConnectedToQuerying)
neverStuck GDBQuerying = (_ ** QueryingToConnected)
neverStuck GDBTraversing = (_ ** TraversingToConnected)
neverStuck GDBDisconnecting = (_ ** DisconnectingToIdle)
