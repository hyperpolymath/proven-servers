-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The TACACS+ session: which state changes are allowed, and what that guarantees.--
-- tools/check-transitions.sh asks the compiled Zig code about every pair of states and compares the
-- answers with this relation.

module TACACSABI.Transitions

import TACACSABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidSessionTransition : SessionState -> SessionState -> Type where
  ||| Authentication starts.
  Begin : ValidSessionTransition SSIdle SSAuthenticating
  ||| Authentication passed.
  AuthenPass : ValidSessionTransition SSAuthenticating SSAuthorizing
  ||| Authorization passed.
  AuthorPass : ValidSessionTransition SSAuthorizing SSActive
  ||| Authentication failed or was given up.
  AuthenAbort : ValidSessionTransition SSAuthenticating SSClosing
  ||| Authorization failed or was given up.
  AuthorAbort : ValidSessionTransition SSAuthorizing SSClosing
  ||| The session ends.
  EndSession : ValidSessionTransition SSActive SSClosing
  ||| Everything is released.
  Cleanup : ValidSessionTransition SSClosing SSIdle

||| A run of the server: one allowed change after another.
public export
data Run : SessionState -> SessionState -> Type where
  Done : Run s s
  (::) : ValidSessionTransition a b -> Run b c -> Run a c

||| At some point the run is in state `m`.
public export
data Visits : (m : SessionState) -> Run a c -> Type where
  Now   : {0 run : Run m c} -> Visits m run
  Later : Visits m rest -> Visits m (step :: rest)

||| The states a server can be in without ever having been in SSAuthorizing.
public export
data Before : SessionState -> Type where
  BeforeIdle : Before SSIdle
  BeforeAuthenticating : Before SSAuthenticating
  BeforeClosing : Before SSClosing

||| One change either stays among those states or leads into SSAuthorizing.
step : ValidSessionTransition a b -> Before a -> Either (Before b) (b = SSAuthorizing)
step Begin BeforeIdle = Left BeforeAuthenticating
step AuthenPass BeforeAuthenticating = Right Refl
step AuthenAbort BeforeAuthenticating = Left BeforeClosing
step Cleanup BeforeClosing = Left BeforeIdle

||| A run that starts there ends there, unless it passes through SSAuthorizing.
public export
gate : Before a -> (run : Run a c) -> Either (Before c) (Visits SSAuthorizing run)
gate b Done = Left b
gate b (s :: rest) = case step s b of
  Left b' => case gate b' rest of
    Left end => Left end
    Right v  => Right (Later v)
  Right Refl => Right (Later Now)

||| No session is active unless authentication passed and authorization began.
public export
activeNeedsAuthorization : (run : Run SSIdle SSActive) -> Visits SSAuthorizing run
activeNeedsAuthorization run = case gate BeforeIdle run of
  Right v => v
  Left _ impossible
