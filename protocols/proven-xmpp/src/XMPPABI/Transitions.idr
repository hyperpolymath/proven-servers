-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The XMPP stream: its states, which changes are allowed, and what that guarantees.--
-- tools/check-transitions.sh asks the compiled Zig code about every pair of states and compares the
-- answers with this relation.

module XMPPABI.Transitions


%default total

||| Where a stream is in its life.
public export
data StreamState : Type where
  ||| No connection.
  Disconnected : StreamState
  ||| Connected, not authenticated.
  Connected : StreamState
  ||| The user has authenticated.
  Authenticated : StreamState
  ||| A resource is bound, so messages can flow.
  Bound : StreamState
  ||| The stream has failed.
  Failed : StreamState

||| The number that stands for a StreamState across the C interface.
public export
streamStateToTag : StreamState -> Bits8
streamStateToTag Disconnected = 0
streamStateToTag Connected = 1
streamStateToTag Authenticated = 2
streamStateToTag Bound = 3
streamStateToTag Failed = 4

||| Read the number back; an unknown one gives Nothing.
public export
tagToStreamState : Bits8 -> Maybe StreamState
tagToStreamState 0 = Just Disconnected
tagToStreamState 1 = Just Connected
tagToStreamState 2 = Just Authenticated
tagToStreamState 3 = Just Bound
tagToStreamState 4 = Just Failed
tagToStreamState _ = Nothing

||| Reading back an encoded StreamState gives the one you started with.
public export
streamStateRoundtrip : (x : StreamState) -> tagToStreamState (streamStateToTag x) = Just x
streamStateRoundtrip Disconnected = Refl
streamStateRoundtrip Connected = Refl
streamStateRoundtrip Authenticated = Refl
streamStateRoundtrip Bound = Refl
streamStateRoundtrip Failed = Refl

||| The state changes that the server allows.
public export
data ValidStreamTransition : StreamState -> StreamState -> Type where
  ||| The stream is opened.
  Connect : ValidStreamTransition Disconnected Connected
  ||| The user has authenticated.
  Authenticate : ValidStreamTransition Connected Authenticated
  ||| A resource is bound.
  BindResource : ValidStreamTransition Authenticated Bound
  ||| The stream fails before authentication.
  FailConnected : ValidStreamTransition Connected Failed
  ||| The stream fails after authentication.
  FailAuthenticated : ValidStreamTransition Authenticated Failed
  ||| The stream fails while in use.
  FailBound : ValidStreamTransition Bound Failed
  ||| Closed before authentication.
  CloseConnected : ValidStreamTransition Connected Disconnected
  ||| Closed after authentication.
  CloseAuthenticated : ValidStreamTransition Authenticated Disconnected
  ||| Closed while in use.
  CloseBound : ValidStreamTransition Bound Disconnected
  ||| A failed stream is cleaned up.
  Recover : ValidStreamTransition Failed Disconnected

||| A run of the server: one allowed change after another.
public export
data Run : StreamState -> StreamState -> Type where
  Done : Run s s
  (::) : ValidStreamTransition a b -> Run b c -> Run a c

||| At some point the run is in state `m`.
public export
data Visits : (m : StreamState) -> Run a c -> Type where
  Now   : {0 run : Run m c} -> Visits m run
  Later : Visits m rest -> Visits m (step :: rest)

||| The states a server can be in without ever having been in Authenticated.
public export
data Before : StreamState -> Type where
  BeforeDisconnected : Before Disconnected
  BeforeConnected : Before Connected
  BeforeFailed : Before Failed

||| One change either stays among those states or leads into Authenticated.
step : ValidStreamTransition a b -> Before a -> Either (Before b) (b = Authenticated)
step Connect BeforeDisconnected = Left BeforeConnected
step Authenticate BeforeConnected = Right Refl
step FailConnected BeforeConnected = Left BeforeFailed
step CloseConnected BeforeConnected = Left BeforeDisconnected
step Recover BeforeFailed = Left BeforeDisconnected

||| A run that starts there ends there, unless it passes through Authenticated.
public export
gate : Before a -> (run : Run a c) -> Either (Before c) (Visits Authenticated run)
gate b Done = Left b
gate b (s :: rest) = case step s b of
  Left b' => case gate b' rest of
    Left end => Left end
    Right v  => Right (Later v)
  Right Refl => Right (Later Now)

||| No resource is bound unless a user has authenticated.
public export
boundNeedsAuthentication : (run : Run Disconnected Bound) -> Visits Authenticated run
boundNeedsAuthentication run = case gate BeforeDisconnected run of
  Right v => v
  Left _ impossible
