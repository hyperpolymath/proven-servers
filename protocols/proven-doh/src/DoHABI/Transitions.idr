-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the doh server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module DoHABI.Transitions

import DoHABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidSessionTransition : SessionState -> SessionState -> Type where
  ||| From Idle to Bound.
  IdleToBound : ValidSessionTransition SSIdle SSBound
  ||| From Bound to Serving.
  BoundToServing : ValidSessionTransition SSBound SSServing
  ||| From Bound to Shutdown.
  BoundToShutdown : ValidSessionTransition SSBound SSShutdown
  ||| From Serving to Bound: all paths removed.
  ServingToBound : ValidSessionTransition SSServing SSBound
  ||| Stays in Serving: add more paths.
  StayServing : ValidSessionTransition SSServing SSServing
  ||| From Serving to Resolving.
  ServingToResolving : ValidSessionTransition SSServing SSResolving
  ||| From Serving to Shutdown.
  ServingToShutdown : ValidSessionTransition SSServing SSShutdown
  ||| From Resolving to Serving.
  ResolvingToServing : ValidSessionTransition SSResolving SSServing
  ||| Stays in Resolving.
  StayResolving : ValidSessionTransition SSResolving SSResolving
  ||| From Resolving to Shutdown.
  ResolvingToShutdown : ValidSessionTransition SSResolving SSShutdown
  ||| From Shutdown to Idle.
  ShutdownToIdle : ValidSessionTransition SSShutdown SSIdle

||| A run of the server: one allowed change after another.
public export
data Run : SessionState -> SessionState -> Type where
  Done : Run s s
  (::) : ValidSessionTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : SessionState) -> Run SSIdle s
reached SSIdle = Done
reached SSBound = IdleToBound :: Done
reached SSServing = IdleToBound :: BoundToServing :: Done
reached SSResolving = IdleToBound :: BoundToServing :: ServingToResolving :: Done
reached SSShutdown = IdleToBound :: BoundToShutdown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : SessionState) -> (t : SessionState ** ValidSessionTransition s t)
neverStuck SSIdle = (_ ** IdleToBound)
neverStuck SSBound = (_ ** BoundToServing)
neverStuck SSServing = (_ ** ServingToBound)
neverStuck SSResolving = (_ ** ResolvingToServing)
neverStuck SSShutdown = (_ ** ShutdownToIdle)
