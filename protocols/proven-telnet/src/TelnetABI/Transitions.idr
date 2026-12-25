-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the telnet server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module TelnetABI.Transitions

import TelnetABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidSessionTransition : SessionState -> SessionState -> Type where
  ||| From Idle to Negotiating.
  IdleToNegotiating : ValidSessionTransition SSIdle SSNegotiating
  ||| From Negotiating to Active.
  NegotiatingToActive : ValidSessionTransition SSNegotiating SSActive
  ||| From Negotiating to Closing.
  NegotiatingToClosing : ValidSessionTransition SSNegotiating SSClosing
  ||| From Active to Subneg.
  ActiveToSubneg : ValidSessionTransition SSActive SSSubneg
  ||| From Active to Closing.
  ActiveToClosing : ValidSessionTransition SSActive SSClosing
  ||| From Subneg to Active.
  SubnegToActive : ValidSessionTransition SSSubneg SSActive
  ||| From Subneg to Closing.
  SubnegToClosing : ValidSessionTransition SSSubneg SSClosing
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
reached SSNegotiating = IdleToNegotiating :: Done
reached SSActive = IdleToNegotiating :: NegotiatingToActive :: Done
reached SSSubneg = IdleToNegotiating :: NegotiatingToActive :: ActiveToSubneg :: Done
reached SSClosing = IdleToNegotiating :: NegotiatingToClosing :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : SessionState) -> (t : SessionState ** ValidSessionTransition s t)
neverStuck SSIdle = (_ ** IdleToNegotiating)
neverStuck SSNegotiating = (_ ** NegotiatingToActive)
neverStuck SSActive = (_ ** ActiveToSubneg)
neverStuck SSSubneg = (_ ** SubnegToActive)
neverStuck SSClosing = (_ ** ClosingToIdle)
