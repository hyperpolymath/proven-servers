-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the caldav server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module CalDAVABI.Transitions

import CalDAVABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidServerTransition : ServerState -> ServerState -> Type where
  ||| From Idle to Bound.
  IdleToBound : ValidServerTransition SSIdle SSBound
  ||| From Bound to Serving.
  BoundToServing : ValidServerTransition SSBound SSServing
  ||| From Bound to Shutdown.
  BoundToShutdown : ValidServerTransition SSBound SSShutdown
  ||| From Serving to Bound.
  ServingToBound : ValidServerTransition SSServing SSBound
  ||| Stays in Serving.
  StayServing : ValidServerTransition SSServing SSServing
  ||| From Serving to Scheduling.
  ServingToScheduling : ValidServerTransition SSServing SSScheduling
  ||| From Serving to Shutdown.
  ServingToShutdown : ValidServerTransition SSServing SSShutdown
  ||| From Scheduling to Serving.
  SchedulingToServing : ValidServerTransition SSScheduling SSServing
  ||| Stays in Scheduling.
  StayScheduling : ValidServerTransition SSScheduling SSScheduling
  ||| From Scheduling to Shutdown.
  SchedulingToShutdown : ValidServerTransition SSScheduling SSShutdown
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
reached SSBound = IdleToBound :: Done
reached SSServing = IdleToBound :: BoundToServing :: Done
reached SSScheduling = IdleToBound :: BoundToServing :: ServingToScheduling :: Done
reached SSShutdown = IdleToBound :: BoundToShutdown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : ServerState) -> (t : ServerState ** ValidServerTransition s t)
neverStuck SSIdle = (_ ** IdleToBound)
neverStuck SSBound = (_ ** BoundToServing)
neverStuck SSServing = (_ ** ServingToBound)
neverStuck SSScheduling = (_ ** SchedulingToServing)
neverStuck SSShutdown = (_ ** ShutdownToIdle)
