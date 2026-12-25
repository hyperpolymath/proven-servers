-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the ocsp server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module OCSPABI.Transitions

import OCSPABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidResponderTransition : ResponderState -> ResponderState -> Type where
  ||| From Idle to Ready.
  IdleToReady : ValidResponderTransition RSIdle RSReady
  ||| From Ready to Processing.
  ReadyToProcessing : ValidResponderTransition RSReady RSProcessing
  ||| From Ready to Closing.
  ReadyToClosing : ValidResponderTransition RSReady RSClosing
  ||| From Processing to Ready: direct.
  ProcessingToReady : ValidResponderTransition RSProcessing RSReady
  ||| From Processing to Signing.
  ProcessingToSigning : ValidResponderTransition RSProcessing RSSigning
  ||| From Processing to Closing.
  ProcessingToClosing : ValidResponderTransition RSProcessing RSClosing
  ||| From Signing to Ready.
  SigningToReady : ValidResponderTransition RSSigning RSReady
  ||| From Closing to Idle.
  ClosingToIdle : ValidResponderTransition RSClosing RSIdle

||| A run of the server: one allowed change after another.
public export
data Run : ResponderState -> ResponderState -> Type where
  Done : Run s s
  (::) : ValidResponderTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : ResponderState) -> Run RSIdle s
reached RSIdle = Done
reached RSReady = IdleToReady :: Done
reached RSProcessing = IdleToReady :: ReadyToProcessing :: Done
reached RSSigning = IdleToReady :: ReadyToProcessing :: ProcessingToSigning :: Done
reached RSClosing = IdleToReady :: ReadyToClosing :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : ResponderState) -> (t : ResponderState ** ValidResponderTransition s t)
neverStuck RSIdle = (_ ** IdleToReady)
neverStuck RSReady = (_ ** ReadyToProcessing)
neverStuck RSProcessing = (_ ** ProcessingToReady)
neverStuck RSSigning = (_ ** SigningToReady)
neverStuck RSClosing = (_ ** ClosingToIdle)
