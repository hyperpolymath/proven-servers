-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
--
-- NTPABI.Transitions: Valid state transition proofs for NTP exchange lifecycle
-- and clock discipline algorithm.
--
-- This module defines the formal verification layer for NTP protocol
-- state machines.  It models two distinct lifecycles:
--
-- 1. NTP Exchange Lifecycle (per-request):
--
--   Idle --ReceiveRequest--> RequestReceived
--     --CalculateTimestamps--> TimestampCalculated
--     --SendResponse--> ResponseSent
--     --ResetExchange--> Idle
--
-- 2. Clock Discipline States (RFC 5905 Section 12):
--
--   Unset --FirstSample--> Spike --Stabilise--> Freq --Lock--> Sync
--     |                      |                    |              |
--     +---PanicOffset------->+---PanicOffset----->+--PanicOff-->Panic
--     |                                                          |
--     +<---Recovery (from Panic to Unset)------------------------+
--
-- Every arrow has exactly one GADT constructor.
-- The type system prevents any transition not listed here.

module NTPABI.Transitions

import Data.Maybe
import NTPABI.Layout

%default total

---------------------------------------------------------------------------
-- ValidExchangeTransition: exhaustive enumeration of legal NTP exchange
-- lifecycle transitions.
---------------------------------------------------------------------------

||| Proof witness that an NTP exchange state transition is valid.
||| Only constructors for legal transitions exist — the type system
||| prevents any transition not listed here.
public export
data ValidExchangeTransition : ExchangeState -> ExchangeState -> Type where
  ||| Idle -> RequestReceived (client request arrives, t1 and t2 captured).
  ReceiveRequest      : ValidExchangeTransition Idle RequestReceived
  ||| RequestReceived -> TimestampCalculated (offset/delay computed from t1,t2,t3).
  CalculateTimestamps : ValidExchangeTransition RequestReceived TimestampCalculated
  ||| TimestampCalculated -> ResponseSent (server response dispatched, t4 recorded).
  SendResponse        : ValidExchangeTransition TimestampCalculated ResponseSent
  ||| ResponseSent -> Idle (exchange complete, ready for next request).
  ResetExchange       : ValidExchangeTransition ResponseSent Idle

---------------------------------------------------------------------------
-- Capability witnesses for exchange states
---------------------------------------------------------------------------

||| Proof that the exchange is idle and can receive a new request.
public export
data CanReceiveRequest : ExchangeState -> Type where
  IdleCanReceive : CanReceiveRequest Idle

||| Proof that the exchange has a request and can calculate timestamps.
public export
data CanCalculate : ExchangeState -> Type where
  ReceivedCanCalculate : CanCalculate RequestReceived

||| Proof that timestamps are calculated and a response can be sent.
public export
data CanSendResponse : ExchangeState -> Type where
  CalculatedCanSend : CanSendResponse TimestampCalculated

||| Proof that the response was sent and the exchange can be reset.
public export
data CanResetExchange : ExchangeState -> Type where
  SentCanReset : CanResetExchange ResponseSent

---------------------------------------------------------------------------
-- Impossibility proofs for exchange transitions
---------------------------------------------------------------------------

||| Cannot receive a request while already processing one.
public export
cannotReceiveWhileProcessing : CanReceiveRequest RequestReceived -> Void
cannotReceiveWhileProcessing _ impossible

||| Cannot drop a received request by going straight back to Idle.
public export
cannotAbandonRequest : ValidExchangeTransition RequestReceived Idle -> Void
cannotAbandonRequest _ impossible

||| Cannot skip calculation and send response directly from Idle.
public export
cannotSendFromIdle : ValidExchangeTransition Idle ResponseSent -> Void
cannotSendFromIdle _ impossible

||| Cannot go backwards from TimestampCalculated to RequestReceived.
public export
cannotUncalculate : ValidExchangeTransition TimestampCalculated RequestReceived -> Void
cannotUncalculate _ impossible

||| Cannot go backwards from ResponseSent to TimestampCalculated.
public export
cannotUnsend : ValidExchangeTransition ResponseSent TimestampCalculated -> Void
cannotUnsend _ impossible

||| Cannot skip straight from Idle to TimestampCalculated.
public export
cannotCalculateWithoutRequest : ValidExchangeTransition Idle TimestampCalculated -> Void
cannotCalculateWithoutRequest _ impossible

||| Cannot skip from RequestReceived to ResponseSent.
public export
cannotSkipCalculation : ValidExchangeTransition RequestReceived ResponseSent -> Void
cannotSkipCalculation _ impossible

---------------------------------------------------------------------------
-- Exchange transition validation function
---------------------------------------------------------------------------

||| Check whether a transition between two exchange states is valid.
||| Returns the proof witness if valid, Nothing otherwise.
public export
validateExchangeTransition : (from : ExchangeState) -> (to : ExchangeState)
                          -> Maybe (ValidExchangeTransition from to)
validateExchangeTransition Idle                RequestReceived     = Just ReceiveRequest
validateExchangeTransition RequestReceived     TimestampCalculated = Just CalculateTimestamps
validateExchangeTransition TimestampCalculated ResponseSent        = Just SendResponse
validateExchangeTransition ResponseSent        Idle                = Just ResetExchange
validateExchangeTransition _                   _                   = Nothing

||| validateExchangeTransition finds a witness for every pair that ValidExchangeTransition allows.
public export
validateExchangeTransitionComplete : ValidExchangeTransition from to -> isJust (validateExchangeTransition from to) = True
validateExchangeTransitionComplete ReceiveRequest      = Refl
validateExchangeTransitionComplete CalculateTimestamps = Refl
validateExchangeTransitionComplete SendResponse        = Refl
validateExchangeTransitionComplete ResetExchange       = Refl

---------------------------------------------------------------------------
-- ValidDisciplineTransition: exhaustive enumeration of legal clock
-- discipline state transitions (RFC 5905 Section 12).
---------------------------------------------------------------------------

||| Proof witness that a clock discipline state transition is valid.
||| Models the NTP clock discipline algorithm's state machine.
public export
data ValidDisciplineTransition : ClockDisciplineState -> ClockDisciplineState -> Type where
  ||| Unset -> Spike (first measurement arrives).
  FirstSample   : ValidDisciplineTransition Unset Spike
  ||| Spike -> Freq (enough samples to begin frequency estimation).
  Stabilise     : ValidDisciplineTransition Spike Freq
  ||| Freq -> Sync (frequency correction complete, phase-lock engaged).
  Lock          : ValidDisciplineTransition Freq Sync
  ||| Unset -> Panic (initial offset exceeds panic threshold).
  PanicFromUnset : ValidDisciplineTransition Unset Panic
  ||| Spike -> Panic (spike exceeds panic threshold).
  PanicFromSpike : ValidDisciplineTransition Spike Panic
  ||| Freq -> Panic (frequency drift exceeds panic threshold).
  PanicFromFreq  : ValidDisciplineTransition Freq Panic
  ||| Sync -> Panic (synchronised clock drifts beyond panic threshold).
  PanicFromSync  : ValidDisciplineTransition Sync Panic
  ||| Panic -> Unset (operator/automatic recovery, restart discipline).
  Recovery       : ValidDisciplineTransition Panic Unset
  ||| Sync -> Freq (lost lock, need to re-estimate frequency).
  LostLock       : ValidDisciplineTransition Sync Freq

---------------------------------------------------------------------------
-- Capability witnesses for discipline states
---------------------------------------------------------------------------

||| Proof that the clock is synchronised and providing corrections.
public export
data IsSynchronised : ClockDisciplineState -> Type where
  SyncIsSynchronised : IsSynchronised Sync

||| Proof that the clock discipline has panicked and needs recovery.
public export
data IsPanicked : ClockDisciplineState -> Type where
  PanicIsPanicked : IsPanicked Panic

---------------------------------------------------------------------------
-- Impossibility proofs for discipline transitions
---------------------------------------------------------------------------

||| Cannot go from Panic directly to Sync (must restart discipline).
public export
cannotPanicToSync : ValidDisciplineTransition Panic Sync -> Void
cannotPanicToSync _ impossible

||| Cannot go from Panic directly to Freq (must restart from Unset).
public export
cannotPanicToFreq : ValidDisciplineTransition Panic Freq -> Void
cannotPanicToFreq _ impossible

||| Cannot go backwards from Freq to Spike.
public export
cannotFreqToSpike : ValidDisciplineTransition Freq Spike -> Void
cannotFreqToSpike _ impossible

||| Cannot skip from Unset directly to Sync.
public export
cannotSkipToSync : ValidDisciplineTransition Unset Sync -> Void
cannotSkipToSync _ impossible

---------------------------------------------------------------------------
-- Discipline transition validation function
---------------------------------------------------------------------------

||| Check whether a transition between two discipline states is valid.
||| Returns the proof witness if valid, Nothing otherwise.
public export
validateDisciplineTransition : (from : ClockDisciplineState) -> (to : ClockDisciplineState)
                            -> Maybe (ValidDisciplineTransition from to)
validateDisciplineTransition Unset Spike = Just FirstSample
validateDisciplineTransition Spike Freq  = Just Stabilise
validateDisciplineTransition Freq  Sync  = Just Lock
validateDisciplineTransition Unset Panic = Just PanicFromUnset
validateDisciplineTransition Spike Panic = Just PanicFromSpike
validateDisciplineTransition Freq  Panic = Just PanicFromFreq
validateDisciplineTransition Sync  Panic = Just PanicFromSync
validateDisciplineTransition Panic Unset = Just Recovery
validateDisciplineTransition Sync  Freq  = Just LostLock
validateDisciplineTransition _     _     = Nothing

||| validateDisciplineTransition finds a witness for every pair that ValidDisciplineTransition allows.
public export
validateDisciplineTransitionComplete : ValidDisciplineTransition from to -> isJust (validateDisciplineTransition from to) = True
validateDisciplineTransitionComplete FirstSample    = Refl
validateDisciplineTransitionComplete Stabilise      = Refl
validateDisciplineTransitionComplete Lock           = Refl
validateDisciplineTransitionComplete PanicFromUnset = Refl
validateDisciplineTransitionComplete PanicFromSpike = Refl
validateDisciplineTransitionComplete PanicFromFreq  = Refl
validateDisciplineTransitionComplete PanicFromSync  = Refl
validateDisciplineTransitionComplete Recovery       = Refl
validateDisciplineTransitionComplete LostLock       = Refl

---------------------------------------------------------------------------
-- Exchange lifecycle GADT: typed sequence of transitions.
-- Ensures that a complete exchange follows the exact protocol order.
---------------------------------------------------------------------------

||| A proof that a sequence of exchange transitions forms a valid
||| protocol run from state `start` to state `end`.
public export
data ExchangeTrace : ExchangeState -> ExchangeState -> Type where
  ||| Empty trace: the exchange is already in the target state.
  Done : ExchangeTrace s s
  ||| A single transition step followed by a continuation trace.
  Step : ValidExchangeTransition s mid
      -> ExchangeTrace mid end
      -> ExchangeTrace s end

||| A complete NTP exchange: Idle -> ResponseSent, without a reset between.
public export
completeExchange : ExchangeTrace Idle ResponseSent
completeExchange = Step ReceiveRequest
                 $ Step CalculateTimestamps
                 $ Step SendResponse
                 $ Done

||| Each state has only one next state, so a run can only follow the order
||| above (going round again after a reset).
public export
exchangeNextUnique : ValidExchangeTransition s a -> ValidExchangeTransition s b -> a = b
exchangeNextUnique ReceiveRequest      ReceiveRequest      = Refl
exchangeNextUnique CalculateTimestamps CalculateTimestamps = Refl
exchangeNextUnique SendResponse        SendResponse        = Refl
exchangeNextUnique ResetExchange       ResetExchange       = Refl

||| A complete NTP exchange cycle: Idle -> Idle (including reset).
public export
fullCycle : ExchangeTrace Idle Idle
fullCycle = Step ReceiveRequest
          $ Step CalculateTimestamps
          $ Step SendResponse
          $ Step ResetExchange
          $ Done

---------------------------------------------------------------------------
-- NTP mode transition validity (RFC 5905 Section 9.2)
--
-- Not all NTP modes can respond to all other modes.  These proofs
-- encode the valid request/response mode pairs from the protocol
-- specification.
---------------------------------------------------------------------------

||| Valid NTP mode response pairs.
||| Only certain mode combinations are valid in NTP exchanges.
||| Client (3) -> Server (4), SymmetricActive (1) -> SymmetricPassive (2).
public export
data ValidModeResponse : Bits8 -> Bits8 -> Type where
  ||| Client request (mode 3) receives Server response (mode 4).
  ClientToServer     : ValidModeResponse 3 4
  ||| Symmetric active (mode 1) receives Symmetric passive (mode 2).
  ActiveToPassive    : ValidModeResponse 1 2

||| Proof: a server cannot respond to another server.
public export
cannotServerToServer : ValidModeResponse 4 4 -> Void
cannotServerToServer _ impossible

||| Proof: a client cannot respond to a client.
public export
cannotClientToClient : ValidModeResponse 3 3 -> Void
cannotClientToClient _ impossible

||| Proof: broadcast (mode 5) does not have a direct response mode.
public export
cannotRespondToBroadcast : ValidModeResponse 5 s -> Void
cannotRespondToBroadcast _ impossible

||| Check whether a mode response pair is valid.
public export
validateModeResponse : (request : Bits8) -> (response : Bits8)
                    -> Maybe (ValidModeResponse request response)
validateModeResponse 3 4 = Just ClientToServer
validateModeResponse 1 2 = Just ActiveToPassive
validateModeResponse _ _ = Nothing

||| validateModeResponse finds a witness for every pair that ValidModeResponse allows.
public export
validateModeResponseComplete : ValidModeResponse from to -> isJust (validateModeResponse from to) = True
validateModeResponseComplete ClientToServer  = Refl
validateModeResponseComplete ActiveToPassive = Refl

---------------------------------------------------------------------------
-- Clock discipline safety invariants
--
-- Properties of whole runs of the clock discipline state machine.
---------------------------------------------------------------------------

||| A run of discipline transitions from one state to another, latest step
||| last.
public export
data DisciplineTrace : ClockDisciplineState -> ClockDisciplineState -> Type where
  ||| The empty run.
  Start : DisciplineTrace s s
  ||| A run followed by one more step.
  Then  : DisciplineTrace s mid
       -> ValidDisciplineTransition mid end
       -> DisciplineTrace s end

||| The given state occurs somewhere in the run.
public export
data Visits : ClockDisciplineState -> DisciplineTrace a b -> Type where
  ||| It is the state the run ends in.
  AtEnd   : {0 t : DisciplineTrace a b} -> Visits b t
  ||| It occurs before the last step.
  Earlier : {0 t : DisciplineTrace a mid} -> {0 step : ValidDisciplineTransition mid b}
         -> Visits st t -> Visits st (Then t step)

||| Every run from Unset to Freq passes through Spike.
public export
disciplineToFreq : (t : DisciplineTrace Unset Freq) -> Visits Spike t
disciplineToFreq (Then _ Stabilise)            = Earlier AtEnd
disciplineToFreq (Then (Then t Lock) LostLock) = Earlier (Earlier (disciplineToFreq t))

||| Proof that the discipline algorithm must pass through Spike and Freq
||| before reaching Sync: every run from Unset to Sync visits both.
public export
disciplineToSync : (t : DisciplineTrace Unset Sync) -> (Visits Spike t, Visits Freq t)
disciplineToSync (Then t Lock) = (Earlier (disciplineToFreq t), Earlier AtEnd)

||| Proof that recovery from Panic always returns to Unset (not directly
||| to Sync or Freq), requiring the full discipline sequence to restart.
public export
panicRecoveryRestartsFromUnset : ValidDisciplineTransition Panic s -> s = Unset
panicRecoveryRestartsFromUnset Recovery = Refl
