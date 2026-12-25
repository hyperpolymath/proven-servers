-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the deception server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module DeceptionABI.Transitions

import DeceptionABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidServerTransition : ServerState -> ServerState -> Type where
  ||| From Idle to Configured.
  IdleToConfigured : ValidServerTransition SSIdle SSConfigured
  ||| From Configured to Monitoring.
  ConfiguredToMonitoring : ValidServerTransition SSConfigured SSMonitoring
  ||| From Configured to Shutdown.
  ConfiguredToShutdown : ValidServerTransition SSConfigured SSShutdown
  ||| From Monitoring to Configured: all decoys removed.
  MonitoringToConfigured : ValidServerTransition SSMonitoring SSConfigured
  ||| Stays in Monitoring: add more decoys.
  StayMonitoring : ValidServerTransition SSMonitoring SSMonitoring
  ||| From Monitoring to Responding.
  MonitoringToResponding : ValidServerTransition SSMonitoring SSResponding
  ||| From Monitoring to Shutdown.
  MonitoringToShutdown : ValidServerTransition SSMonitoring SSShutdown
  ||| From Responding to Monitoring: all alerts resolved.
  RespondingToMonitoring : ValidServerTransition SSResponding SSMonitoring
  ||| Stays in Responding: more triggers.
  StayResponding : ValidServerTransition SSResponding SSResponding
  ||| From Responding to Shutdown.
  RespondingToShutdown : ValidServerTransition SSResponding SSShutdown
  ||| From Shutdown to Idle.
  ShutdownToIdle : ValidServerTransition SSShutdown SSIdle

||| A run of the server: one allowed change after another.
public export
data Run : ServerState -> ServerState -> Type where
  Done : Run s s
  (::) : ValidServerTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : ServerState) -> Run SSIdle s
reached SSIdle = Done
reached SSConfigured = IdleToConfigured :: Done
reached SSMonitoring = IdleToConfigured :: ConfiguredToMonitoring :: Done
reached SSResponding = IdleToConfigured :: ConfiguredToMonitoring :: MonitoringToResponding :: Done
reached SSShutdown = IdleToConfigured :: ConfiguredToShutdown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : ServerState) -> (t : ServerState ** ValidServerTransition s t)
neverStuck SSIdle = (_ ** IdleToConfigured)
neverStuck SSConfigured = (_ ** ConfiguredToMonitoring)
neverStuck SSMonitoring = (_ ** MonitoringToConfigured)
neverStuck SSResponding = (_ ** RespondingToMonitoring)
neverStuck SSShutdown = (_ ** ShutdownToIdle)
