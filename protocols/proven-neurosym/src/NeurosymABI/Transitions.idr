-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the neurosym server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module NeurosymABI.Transitions

import NeurosymABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidNeurosymTransition : NeurosymState -> NeurosymState -> Type where
  ||| From Idle to Ready.
  IdleToReady : ValidNeurosymTransition NSMIdle NSMReady
  ||| From Ready to Inferring.
  ReadyToInferring : ValidNeurosymTransition NSMReady NSMInferring
  ||| From Ready to Reasoning.
  ReadyToReasoning : ValidNeurosymTransition NSMReady NSMReasoning
  ||| From Ready to Shutdown.
  ReadyToShutdown : ValidNeurosymTransition NSMReady NSMShutdown
  ||| From Inferring to Ready: complete.
  InferringToReady : ValidNeurosymTransition NSMInferring NSMReady
  ||| From Inferring to Fusing.
  InferringToFusing : ValidNeurosymTransition NSMInferring NSMFusing
  ||| From Inferring to Shutdown.
  InferringToShutdown : ValidNeurosymTransition NSMInferring NSMShutdown
  ||| From Reasoning to Ready: complete.
  ReasoningToReady : ValidNeurosymTransition NSMReasoning NSMReady
  ||| From Reasoning to Fusing.
  ReasoningToFusing : ValidNeurosymTransition NSMReasoning NSMFusing
  ||| From Reasoning to Shutdown.
  ReasoningToShutdown : ValidNeurosymTransition NSMReasoning NSMShutdown
  ||| From Fusing to Ready: complete.
  FusingToReady : ValidNeurosymTransition NSMFusing NSMReady
  ||| From Fusing to Shutdown.
  FusingToShutdown : ValidNeurosymTransition NSMFusing NSMShutdown
  ||| From Shutdown to Idle.
  ShutdownToIdle : ValidNeurosymTransition NSMShutdown NSMIdle

||| A run of the server: one allowed change after another.
public export
data Run : NeurosymState -> NeurosymState -> Type where
  Done : Run s s
  (::) : ValidNeurosymTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : NeurosymState) -> Run NSMIdle s
reached NSMIdle = Done
reached NSMReady = IdleToReady :: Done
reached NSMInferring = IdleToReady :: ReadyToInferring :: Done
reached NSMReasoning = IdleToReady :: ReadyToReasoning :: Done
reached NSMFusing = IdleToReady :: ReadyToInferring :: InferringToFusing :: Done
reached NSMShutdown = IdleToReady :: ReadyToShutdown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : NeurosymState) -> (t : NeurosymState ** ValidNeurosymTransition s t)
neverStuck NSMIdle = (_ ** IdleToReady)
neverStuck NSMReady = (_ ** ReadyToInferring)
neverStuck NSMInferring = (_ ** InferringToReady)
neverStuck NSMReasoning = (_ ** ReasoningToReady)
neverStuck NSMFusing = (_ ** FusingToReady)
neverStuck NSMShutdown = (_ ** ShutdownToIdle)
