-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The life of a login session: which state changes are allowed, and what that guarantees.--
-- tools/check-transitions.sh asks the compiled Zig code about every pair of states and compares the
-- answers with this relation.

module AuthserverABI.Transitions

import Authserver.Types

%default total

||| The state changes that the server allows.
public export
data ValidSessionTransition : SessionState -> SessionState -> Type where
  ||| The session timed out.
  Expire : ValidSessionTransition Active Expired
  ||| Logged out, or revoked by an administrator.
  Revoke : ValidSessionTransition Active Revoked
  ||| Locked; the user must log in again, which makes a new session.
  Lock : ValidSessionTransition Active Locked

||| A run of the server: one allowed change after another.
public export
data Run : SessionState -> SessionState -> Type where
  Done : Run s s
  (::) : ValidSessionTransition a b -> Run b c -> Run a c

||| The states of a session that is over.
public export
data Ended : SessionState -> Type where
  EndedExpired : Ended Expired
  EndedRevoked : Ended Revoked
  EndedLocked : Ended Locked

||| No change leads out of those states.
public export
endedStep : ValidSessionTransition a b -> Ended a -> Ended b
endedStep Expire _ impossible
endedStep Revoke _ impossible
endedStep Lock _ impossible

||| So no run does either, however long it is.
public export
endedForGood : Run a c -> Ended a -> Ended c
endedForGood Done e = e
endedForGood (s :: rest) e = endedForGood rest (endedStep s e)

||| A session that is over never becomes active again.
public export
overNeverActive : Ended s -> Run s Active -> Void
overNeverActive e run = case endedForGood run e of _ impossible
