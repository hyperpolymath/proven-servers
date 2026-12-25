-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the dot server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module DoTABI.Transitions

import DoTABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidServerTransition : ServerState -> ServerState -> Type where
  ||| From Idle to Bound.
  IdleToBound : ValidServerTransition SVIdle SVBound
  ||| From Bound to Listening.
  BoundToListening : ValidServerTransition SVBound SVListening
  ||| From Bound to Shutdown.
  BoundToShutdown : ValidServerTransition SVBound SVShutdown
  ||| From Listening to Bound: all sessions closed.
  ListeningToBound : ValidServerTransition SVListening SVBound
  ||| Stays in Listening: more sessions.
  StayListening : ValidServerTransition SVListening SVListening
  ||| From Listening to Processing.
  ListeningToProcessing : ValidServerTransition SVListening SVProcessing
  ||| From Listening to Shutdown.
  ListeningToShutdown : ValidServerTransition SVListening SVShutdown
  ||| From Processing to Listening.
  ProcessingToListening : ValidServerTransition SVProcessing SVListening
  ||| Stays in Processing.
  StayProcessing : ValidServerTransition SVProcessing SVProcessing
  ||| From Processing to Shutdown.
  ProcessingToShutdown : ValidServerTransition SVProcessing SVShutdown
  ||| From Shutdown to Idle.
  ShutdownToIdle : ValidServerTransition SVShutdown SVIdle

||| A run of the server: one allowed change after another.
public export
data Run : ServerState -> ServerState -> Type where
  Done : Run s s
  (::) : ValidServerTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : ServerState) -> Run SVIdle s
reached SVIdle = Done
reached SVBound = IdleToBound :: Done
reached SVListening = IdleToBound :: BoundToListening :: Done
reached SVProcessing = IdleToBound :: BoundToListening :: ListeningToProcessing :: Done
reached SVShutdown = IdleToBound :: BoundToShutdown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : ServerState) -> (t : ServerState ** ValidServerTransition s t)
neverStuck SVIdle = (_ ** IdleToBound)
neverStuck SVBound = (_ ** BoundToListening)
neverStuck SVListening = (_ ** ListeningToBound)
neverStuck SVProcessing = (_ ** ProcessingToListening)
neverStuck SVShutdown = (_ ** ShutdownToIdle)
