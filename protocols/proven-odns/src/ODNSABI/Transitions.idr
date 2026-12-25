-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the odns server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module ODNSABI.Transitions

import ODNSABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidSessionTransition : SessionState -> SessionState -> Type where
  ||| From Idle to KeyExchange.
  IdleToKeyExchange : ValidSessionTransition SSIdle SSKeyExchange
  ||| From KeyExchange to Ready.
  KeyExchangeToReady : ValidSessionTransition SSKeyExchange SSReady
  ||| From KeyExchange to Closing.
  KeyExchangeToClosing : ValidSessionTransition SSKeyExchange SSClosing
  ||| From Ready to Processing.
  ReadyToProcessing : ValidSessionTransition SSReady SSProcessing
  ||| From Ready to Closing.
  ReadyToClosing : ValidSessionTransition SSReady SSClosing
  ||| From Processing to Ready.
  ProcessingToReady : ValidSessionTransition SSProcessing SSReady
  ||| From Processing to Closing.
  ProcessingToClosing : ValidSessionTransition SSProcessing SSClosing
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
reached SSKeyExchange = IdleToKeyExchange :: Done
reached SSReady = IdleToKeyExchange :: KeyExchangeToReady :: Done
reached SSProcessing = IdleToKeyExchange :: KeyExchangeToReady :: ReadyToProcessing :: Done
reached SSClosing = IdleToKeyExchange :: KeyExchangeToClosing :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : SessionState) -> (t : SessionState ** ValidSessionTransition s t)
neverStuck SSIdle = (_ ** IdleToKeyExchange)
neverStuck SSKeyExchange = (_ ** KeyExchangeToReady)
neverStuck SSReady = (_ ** ReadyToProcessing)
neverStuck SSProcessing = (_ ** ProcessingToReady)
neverStuck SSClosing = (_ ** ClosingToIdle)
