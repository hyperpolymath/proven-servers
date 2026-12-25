-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the nesy server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module NeSyABI.Transitions

import NeSyABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidNeSyTransition : NeSyState -> NeSyState -> Type where
  ||| From Idle to Ready.
  IdleToReady : ValidNeSyTransition NSIdle NSReady
  ||| From Ready to Reasoning.
  ReadyToReasoning : ValidNeSyTransition NSReady NSReasoning
  ||| From Ready to Verifying.
  ReadyToVerifying : ValidNeSyTransition NSReady NSVerifying
  ||| From Ready to Drift.
  ReadyToDrift : ValidNeSyTransition NSReady NSDrift
  ||| From Ready to Shutdown.
  ReadyToShutdown : ValidNeSyTransition NSReady NSShutdown
  ||| From Reasoning to Ready.
  ReasoningToReady : ValidNeSyTransition NSReasoning NSReady
  ||| From Reasoning to Drift.
  ReasoningToDrift : ValidNeSyTransition NSReasoning NSDrift
  ||| From Reasoning to Shutdown.
  ReasoningToShutdown : ValidNeSyTransition NSReasoning NSShutdown
  ||| From Verifying to Ready.
  VerifyingToReady : ValidNeSyTransition NSVerifying NSReady
  ||| From Verifying to Shutdown.
  VerifyingToShutdown : ValidNeSyTransition NSVerifying NSShutdown
  ||| From Drift to Ready.
  DriftToReady : ValidNeSyTransition NSDrift NSReady
  ||| From Drift to Shutdown.
  DriftToShutdown : ValidNeSyTransition NSDrift NSShutdown
  ||| From Shutdown to Idle.
  ShutdownToIdle : ValidNeSyTransition NSShutdown NSIdle

||| A run of the server: one allowed change after another.
public export
data Run : NeSyState -> NeSyState -> Type where
  Done : Run s s
  (::) : ValidNeSyTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : NeSyState) -> Run NSIdle s
reached NSIdle = Done
reached NSReady = IdleToReady :: Done
reached NSReasoning = IdleToReady :: ReadyToReasoning :: Done
reached NSVerifying = IdleToReady :: ReadyToVerifying :: Done
reached NSDrift = IdleToReady :: ReadyToDrift :: Done
reached NSShutdown = IdleToReady :: ReadyToShutdown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : NeSyState) -> (t : NeSyState ** ValidNeSyTransition s t)
neverStuck NSIdle = (_ ** IdleToReady)
neverStuck NSReady = (_ ** ReadyToReasoning)
neverStuck NSReasoning = (_ ** ReasoningToReady)
neverStuck NSVerifying = (_ ** VerifyingToReady)
neverStuck NSDrift = (_ ** DriftToReady)
neverStuck NSShutdown = (_ ** ShutdownToIdle)
