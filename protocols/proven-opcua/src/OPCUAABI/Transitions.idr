-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the opcua server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module OPCUAABI.Transitions

import OPCUAABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidSessionTransition : SessionState -> SessionState -> Type where
  ||| From Idle to Connected.
  IdleToConnected : ValidSessionTransition SSIdle SSConnected
  ||| From Connected to Created.
  ConnectedToCreated : ValidSessionTransition SSConnected SSCreated
  ||| From Connected to Closing.
  ConnectedToClosing : ValidSessionTransition SSConnected SSClosing
  ||| From Created to Activated.
  CreatedToActivated : ValidSessionTransition SSCreated SSActivated
  ||| From Created to Closing.
  CreatedToClosing : ValidSessionTransition SSCreated SSClosing
  ||| From Activated to Monitoring.
  ActivatedToMonitoring : ValidSessionTransition SSActivated SSMonitoring
  ||| From Activated to Closing.
  ActivatedToClosing : ValidSessionTransition SSActivated SSClosing
  ||| From Monitoring to Activated.
  MonitoringToActivated : ValidSessionTransition SSMonitoring SSActivated
  ||| Stays in Monitoring.
  StayMonitoring : ValidSessionTransition SSMonitoring SSMonitoring
  ||| From Monitoring to Closing.
  MonitoringToClosing : ValidSessionTransition SSMonitoring SSClosing
  ||| From Closing to Idle.
  ClosingToIdle : ValidSessionTransition SSClosing SSIdle

||| A run of the server: one allowed change after another.
public export
data Run : SessionState -> SessionState -> Type where
  Done : Run s s
  (::) : ValidSessionTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : SessionState) -> Run SSIdle s
reached SSIdle = Done
reached SSConnected = IdleToConnected :: Done
reached SSCreated = IdleToConnected :: ConnectedToCreated :: Done
reached SSActivated = IdleToConnected :: ConnectedToCreated :: CreatedToActivated :: Done
reached SSMonitoring = IdleToConnected :: ConnectedToCreated :: CreatedToActivated :: ActivatedToMonitoring :: Done
reached SSClosing = IdleToConnected :: ConnectedToClosing :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : SessionState) -> (t : SessionState ** ValidSessionTransition s t)
neverStuck SSIdle = (_ ** IdleToConnected)
neverStuck SSConnected = (_ ** ConnectedToCreated)
neverStuck SSCreated = (_ ** CreatedToActivated)
neverStuck SSActivated = (_ ** ActivatedToMonitoring)
neverStuck SSMonitoring = (_ ** MonitoringToActivated)
neverStuck SSClosing = (_ ** ClosingToIdle)
