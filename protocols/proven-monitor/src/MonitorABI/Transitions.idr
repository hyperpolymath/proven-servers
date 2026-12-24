-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the monitor server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module MonitorABI.Transitions

import MonitorABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidMonitorTransition : MonitorState -> MonitorState -> Type where
  ||| From Idle to Configured.
  IdleToConfigured : ValidMonitorTransition MSIdle MSConfigured
  ||| From Configured to Running.
  ConfiguredToRunning : ValidMonitorTransition MSConfigured MSRunning
  ||| From Configured to Shutdown.
  ConfiguredToShutdown : ValidMonitorTransition MSConfigured MSShutdown
  ||| From Running to Paused.
  RunningToPaused : ValidMonitorTransition MSRunning MSPaused
  ||| From Running to Alerting.
  RunningToAlerting : ValidMonitorTransition MSRunning MSAlerting
  ||| From Running to Shutdown.
  RunningToShutdown : ValidMonitorTransition MSRunning MSShutdown
  ||| From Paused to Running.
  PausedToRunning : ValidMonitorTransition MSPaused MSRunning
  ||| From Paused to Shutdown.
  PausedToShutdown : ValidMonitorTransition MSPaused MSShutdown
  ||| From Alerting to Running: alert resolved.
  AlertingToRunning : ValidMonitorTransition MSAlerting MSRunning
  ||| From Alerting to Paused.
  AlertingToPaused : ValidMonitorTransition MSAlerting MSPaused
  ||| Stays in Alerting.
  StayAlerting : ValidMonitorTransition MSAlerting MSAlerting
  ||| From Alerting to Shutdown.
  AlertingToShutdown : ValidMonitorTransition MSAlerting MSShutdown
  ||| From Shutdown to Idle.
  ShutdownToIdle : ValidMonitorTransition MSShutdown MSIdle

||| A run of the server: one allowed change after another.
public export
data Run : MonitorState -> MonitorState -> Type where
  Done : Run s s
  (::) : ValidMonitorTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : MonitorState) -> Run MSIdle s
reached MSIdle = Done
reached MSConfigured = IdleToConfigured :: Done
reached MSRunning = IdleToConfigured :: ConfiguredToRunning :: Done
reached MSPaused = IdleToConfigured :: ConfiguredToRunning :: RunningToPaused :: Done
reached MSAlerting = IdleToConfigured :: ConfiguredToRunning :: RunningToAlerting :: Done
reached MSShutdown = IdleToConfigured :: ConfiguredToShutdown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : MonitorState) -> (t : MonitorState ** ValidMonitorTransition s t)
neverStuck MSIdle = (_ ** IdleToConfigured)
neverStuck MSConfigured = (_ ** ConfiguredToRunning)
neverStuck MSRunning = (_ ** RunningToPaused)
neverStuck MSPaused = (_ ** PausedToRunning)
neverStuck MSAlerting = (_ ** AlertingToRunning)
neverStuck MSShutdown = (_ ** ShutdownToIdle)
