-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the bfd server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module BFDABI.Transitions

import BFDABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidSessionTransition : SessionState -> SessionState -> Type where
  ||| From Idle to Down.
  IdleToDown : ValidSessionTransition SSIdle SSDown
  ||| From Down to Negotiating.
  DownToNegotiating : ValidSessionTransition SSDown SSNegotiating
  ||| From Down to Teardown.
  DownToTeardown : ValidSessionTransition SSDown SSTeardown
  ||| From Negotiating to Established.
  NegotiatingToEstablished : ValidSessionTransition SSNegotiating SSEstablished
  ||| From Negotiating to Teardown.
  NegotiatingToTeardown : ValidSessionTransition SSNegotiating SSTeardown
  ||| From Established to Down: peer down.
  EstablishedToDown : ValidSessionTransition SSEstablished SSDown
  ||| From Established to Teardown.
  EstablishedToTeardown : ValidSessionTransition SSEstablished SSTeardown
  ||| From Teardown to Idle.
  TeardownToIdle : ValidSessionTransition SSTeardown SSIdle

||| A run of the server: one allowed change after another.
public export
data Run : SessionState -> SessionState -> Type where
  Done : Run s s
  (::) : ValidSessionTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : SessionState) -> Run SSIdle s
reached SSIdle = Done
reached SSDown = IdleToDown :: Done
reached SSNegotiating = IdleToDown :: DownToNegotiating :: Done
reached SSEstablished = IdleToDown :: DownToNegotiating :: NegotiatingToEstablished :: Done
reached SSTeardown = IdleToDown :: DownToTeardown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : SessionState) -> (t : SessionState ** ValidSessionTransition s t)
neverStuck SSIdle = (_ ** IdleToDown)
neverStuck SSDown = (_ ** DownToNegotiating)
neverStuck SSNegotiating = (_ ** NegotiatingToEstablished)
neverStuck SSEstablished = (_ ** EstablishedToDown)
neverStuck SSTeardown = (_ ** TeardownToIdle)
