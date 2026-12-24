-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The life of a key: which state changes are allowed, and what that guarantees.--
-- tools/check-transitions.sh asks the compiled Zig code about every pair of states and compares the
-- answers with this relation.

module KMSABI.Transitions

import KMS.Types

%default total

||| The state changes that the server allows.
public export
data ValidKeyTransition : KeyState -> KeyState -> Type where
  ||| The key comes into use.
  Activate : ValidKeyTransition PreActive Active
  ||| Never used, and destroyed.
  Discard : ValidKeyTransition PreActive Destroyed
  ||| Compromised before it was ever used.
  LeakEarly : ValidKeyTransition PreActive Compromised
  ||| Taken out of use.
  Deactivate : ValidKeyTransition Active Deactivated
  ||| Compromised while in use.
  Leak : ValidKeyTransition Active Compromised
  ||| Destroyed while in use.
  DestroyActive : ValidKeyTransition Active Destroyed
  ||| Destroyed after use.
  DestroyOld : ValidKeyTransition Deactivated Destroyed
  ||| Found compromised after use.
  LeakOld : ValidKeyTransition Deactivated Compromised
  ||| A compromised key is destroyed.
  DestroyLeaked : ValidKeyTransition Compromised DestroyedCompromised

||| A run of the server: one allowed change after another.
public export
data Run : KeyState -> KeyState -> Type where
  Done : Run s s
  (::) : ValidKeyTransition a b -> Run b c -> Run a c

||| The states of a key that is no longer in use.
public export
data Ended : KeyState -> Type where
  EndedDeactivated : Ended Deactivated
  EndedCompromised : Ended Compromised
  EndedDestroyed : Ended Destroyed
  EndedDestroyedCompromised : Ended DestroyedCompromised

||| No change leads out of those states.
public export
endedStep : ValidKeyTransition a b -> Ended a -> Ended b
endedStep DestroyOld _ = EndedDestroyed
endedStep LeakOld _ = EndedCompromised
endedStep DestroyLeaked _ = EndedDestroyedCompromised

||| So no run does either, however long it is.
public export
endedForGood : Run a c -> Ended a -> Ended c
endedForGood Done e = e
endedForGood (s :: rest) e = endedForGood rest (endedStep s e)

||| A compromised key never comes back into use.
public export
compromisedNeverActive : Run Compromised Active -> Void
compromisedNeverActive run = case endedForGood run EndedCompromised of _ impossible

||| A destroyed key never comes back into use.
public export
destroyedNeverActive : Run Destroyed Active -> Void
destroyedNeverActive run = case endedForGood run EndedDestroyed of _ impossible
