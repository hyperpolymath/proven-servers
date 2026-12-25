-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the mdns server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module MdnsABI.Transitions

import MdnsABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidResponderTransition : ResponderState -> ResponderState -> Type where
  ||| From Idle to Probing.
  IdleToProbing : ValidResponderTransition RSIdle RSProbing
  ||| From Probing to Idle: conflict withdraw.
  ProbingToIdle : ValidResponderTransition RSProbing RSIdle
  ||| From Probing to Announcing.
  ProbingToAnnouncing : ValidResponderTransition RSProbing RSAnnouncing
  ||| From Probing to ShuttingDown.
  ProbingToShuttingDown : ValidResponderTransition RSProbing RSShuttingDown
  ||| From Announcing to Running.
  AnnouncingToRunning : ValidResponderTransition RSAnnouncing RSRunning
  ||| From Announcing to ShuttingDown.
  AnnouncingToShuttingDown : ValidResponderTransition RSAnnouncing RSShuttingDown
  ||| From Running to Idle: conflict withdraw.
  RunningToIdle : ValidResponderTransition RSRunning RSIdle
  ||| From Running to Probing: conflict re-probe.
  RunningToProbing : ValidResponderTransition RSRunning RSProbing
  ||| From Running to ShuttingDown.
  RunningToShuttingDown : ValidResponderTransition RSRunning RSShuttingDown
  ||| From ShuttingDown to Idle.
  ShuttingDownToIdle : ValidResponderTransition RSShuttingDown RSIdle

||| A run of the server: one allowed change after another.
public export
data Run : ResponderState -> ResponderState -> Type where
  Done : Run s s
  (::) : ValidResponderTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : ResponderState) -> Run RSIdle s
reached RSIdle = Done
reached RSProbing = IdleToProbing :: Done
reached RSAnnouncing = IdleToProbing :: ProbingToAnnouncing :: Done
reached RSRunning = IdleToProbing :: ProbingToAnnouncing :: AnnouncingToRunning :: Done
reached RSShuttingDown = IdleToProbing :: ProbingToShuttingDown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : ResponderState) -> (t : ResponderState ** ValidResponderTransition s t)
neverStuck RSIdle = (_ ** IdleToProbing)
neverStuck RSProbing = (_ ** ProbingToIdle)
neverStuck RSAnnouncing = (_ ** AnnouncingToRunning)
neverStuck RSRunning = (_ ** RunningToIdle)
neverStuck RSShuttingDown = (_ ** ShuttingDownToIdle)
