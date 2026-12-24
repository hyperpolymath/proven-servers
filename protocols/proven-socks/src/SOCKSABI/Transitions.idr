-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The SOCKS connection: which state changes are allowed, and what that guarantees.--
-- tools/check-transitions.sh asks the compiled Zig code about every pair of states and compares the
-- answers with this relation.

module SOCKSABI.Transitions

import SOCKS.Types

%default total

||| The number that stands for a State across the C interface.
public export
stateToTag : State -> Bits8
stateToTag Initial = 0
stateToTag Authenticating = 1
stateToTag Authenticated = 2
stateToTag Connecting = 3
stateToTag Established = 4
stateToTag Closed = 5

||| Read the number back; an unknown one gives Nothing.
public export
tagToState : Bits8 -> Maybe State
tagToState 0 = Just Initial
tagToState 1 = Just Authenticating
tagToState 2 = Just Authenticated
tagToState 3 = Just Connecting
tagToState 4 = Just Established
tagToState 5 = Just Closed
tagToState _ = Nothing

||| Reading back an encoded State gives the one you started with.
public export
stateRoundtrip : (x : State) -> tagToState (stateToTag x) = Just x
stateRoundtrip Initial = Refl
stateRoundtrip Authenticating = Refl
stateRoundtrip Authenticated = Refl
stateRoundtrip Connecting = Refl
stateRoundtrip Established = Refl
stateRoundtrip Closed = Refl

||| The state changes that the server allows.
public export
data ValidStateTransition : State -> State -> Type where
  ||| The method is agreed.
  Greet : ValidStateTransition Initial Authenticating
  ||| Authentication passed, or none was required.
  AuthPass : ValidStateTransition Authenticating Authenticated
  ||| Authentication failed.
  AuthFail : ValidStateTransition Authenticating Closed
  ||| The client asks for a connection.
  Request : ValidStateTransition Authenticated Connecting
  ||| The connection is made.
  ConnectOk : ValidStateTransition Connecting Established
  ||| The connection could not be made.
  ConnectFail : ValidStateTransition Connecting Closed
  ||| The connection ends.
  Finish : ValidStateTransition Established Closed
  ||| The client leaves at once.
  AbortInitial : ValidStateTransition Initial Closed

||| A run of the server: one allowed change after another.
public export
data Run : State -> State -> Type where
  Done : Run s s
  (::) : ValidStateTransition a b -> Run b c -> Run a c

||| At some point the run is in state `m`.
public export
data Visits : (m : State) -> Run a c -> Type where
  Now   : {0 run : Run m c} -> Visits m run
  Later : Visits m rest -> Visits m (step :: rest)

||| The states a server can be in without ever having been in Authenticated.
public export
data Before : State -> Type where
  BeforeInitial : Before Initial
  BeforeAuthenticating : Before Authenticating
  BeforeClosed : Before Closed

||| One change either stays among those states or leads into Authenticated.
step : ValidStateTransition a b -> Before a -> Either (Before b) (b = Authenticated)
step Greet BeforeInitial = Left BeforeAuthenticating
step AuthPass BeforeAuthenticating = Right Refl
step AuthFail BeforeAuthenticating = Left BeforeClosed
step AbortInitial BeforeInitial = Left BeforeClosed

||| A run that starts there ends there, unless it passes through Authenticated.
public export
gate : Before a -> (run : Run a c) -> Either (Before c) (Visits Authenticated run)
gate b Done = Left b
gate b (s :: rest) = case step s b of
  Left b' => case gate b' rest of
    Left end => Left end
    Right v  => Right (Later v)
  Right Refl => Right (Later Now)

||| Nothing is relayed unless the authentication step was passed.
public export
relayNeedsAuthentication : (run : Run Initial Established) -> Visits Authenticated run
relayNeedsAuthentication run = case gate BeforeInitial run of
  Right v => v
  Left _ impossible
