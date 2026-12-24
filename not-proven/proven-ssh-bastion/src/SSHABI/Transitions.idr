-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
--
-- SSHABI.Transitions: Valid SSH session state transitions with audit logging.
--
-- Models the SSH bastion session lifecycle (RFCs 4253/4252/4254):
--
--   Connected -> KeyExchanged -> Authenticated -> ChannelOpen -> Active -> Closed
--
-- Bastion-specific invariants:
--   - Every transition carries an audit record (a timestamp and a text).
--     The record is a value supplied by the caller; that it was written to
--     a log is not proved here.
--   - Session recording capability is tracked at the type level
--   - Closed is terminal — no transition is possible
--   - Cannot skip states (no Connected -> Authenticated shortcut)
--   - Re-keying stays in Active; it does not return to KeyExchanged
--
-- The main property, activeNeedsKexAndAuth: every audit trail that leads
-- from Connected to Active passes through KeyExchanged and Authenticated.

module SSHABI.Transitions

import SSH.Session
import SSH.Channel

%default total

---------------------------------------------------------------------------
-- Bastion Session States (extended from SSH.Session.SessionState)
---------------------------------------------------------------------------

||| Bastion-specific session states.
||| These extend the SSH protocol states with channel lifecycle awareness.
|||
||| Connected      = TCP connected, version exchange in progress
||| KeyExchanged   = Key exchange complete (NEWKEYS sent/received)
||| Authenticated  = User authentication successful
||| ChannelOpen    = At least one channel opened
||| Active         = Channel confirmed, data can flow
||| Closed         = Session terminated
public export
data BastionState : Type where
  Connected     : BastionState
  KeyExchanged  : BastionState
  Authenticated : BastionState
  ChannelOpen   : BastionState
  Active        : BastionState
  Closed        : BastionState

public export
Eq BastionState where
  Connected     == Connected     = True
  KeyExchanged  == KeyExchanged  = True
  Authenticated == Authenticated = True
  ChannelOpen   == ChannelOpen   = True
  Active        == Active        = True
  Closed        == Closed        = True
  _             == _             = False

public export
Show BastionState where
  show Connected     = "Connected"
  show KeyExchanged  = "KeyExchanged"
  show Authenticated = "Authenticated"
  show ChannelOpen   = "ChannelOpen"
  show Active        = "Active"
  show Closed        = "Closed"

---------------------------------------------------------------------------
-- Audit Evidence
---------------------------------------------------------------------------

||| The audit record attached to a transition.
||| Each constructor of ValidBastionTransition takes one, so a transition
||| cannot be written down without it. Anyone can build such a record, so it
||| does not show that anything was logged.
public export
data AuditEvidence : Type where
  ||| Audit record with timestamp (seconds since epoch) and description.
  MkAuditEvidence : (timestamp : Bits64) -> (description : String) -> AuditEvidence

public export
Show AuditEvidence where
  show (MkAuditEvidence ts desc) = "[" ++ show ts ++ "] " ++ desc

---------------------------------------------------------------------------
-- Session Recording
---------------------------------------------------------------------------

||| Whether session recording is enabled for this session.
||| Tracked at the type level so that recording state is always known.
public export
data RecordingState : Type where
  ||| Session data is being recorded for audit/compliance
  Recording    : RecordingState
  ||| Session data is NOT being recorded
  NotRecording : RecordingState

public export
Eq RecordingState where
  Recording    == Recording    = True
  NotRecording == NotRecording = True
  _            == _            = False

---------------------------------------------------------------------------
-- ValidBastionTransition: exhaustive enumeration of legal transitions
---------------------------------------------------------------------------

||| Proof witness that a bastion session state transition is valid.
||| Every constructor takes an AuditEvidence record.
public export
data ValidBastionTransition : BastionState -> BastionState -> Type where
  ||| Connected -> KeyExchanged (key exchange complete, NEWKEYS sent).
  ||| Audit: logs the negotiated algorithms.
  KexDone             : AuditEvidence -> ValidBastionTransition Connected KeyExchanged

  ||| KeyExchanged -> Authenticated (user authentication successful).
  ||| Audit: logs the authenticated username and method.
  AuthSuccess         : AuditEvidence -> ValidBastionTransition KeyExchanged Authenticated

  ||| Authenticated -> ChannelOpen (first channel opened).
  ||| Audit: logs the channel type and ID.
  FirstChannelOpened  : AuditEvidence -> ValidBastionTransition Authenticated ChannelOpen

  ||| ChannelOpen -> Active (channel confirmed, data can flow).
  ||| Audit: logs the confirmed channel parameters.
  ChannelConfirmed    : AuditEvidence -> ValidBastionTransition ChannelOpen Active

  ||| Active -> Active (re-keying: data continues to flow during rekey).
  ||| Audit: logs the rekey event.
  Rekey               : AuditEvidence -> ValidBastionTransition Active Active

  ||| Active -> Active (additional channel opened on active session).
  ||| Audit: logs the new channel type and ID.
  AdditionalChannel   : AuditEvidence -> ValidBastionTransition Active Active

  ||| Active -> Active (channel data transferred — recorded if enabled).
  ||| Audit: logs data transfer size.
  DataTransferred     : AuditEvidence -> ValidBastionTransition Active Active

  ||| Active -> Closed (graceful disconnect from active session).
  ||| Audit: logs disconnect reason and session duration.
  GracefulDisconnect  : AuditEvidence -> ValidBastionTransition Active Closed

  ||| Connected -> Closed (disconnect during version exchange).
  ||| Audit: logs the reason for early termination.
  AbortConnected      : AuditEvidence -> ValidBastionTransition Connected Closed

  ||| KeyExchanged -> Closed (disconnect during authentication phase).
  ||| Audit: logs the reason (e.g., auth timeout, invalid credentials).
  AbortKeyExchanged   : AuditEvidence -> ValidBastionTransition KeyExchanged Closed

  ||| Authenticated -> Closed (disconnect before any channel opened).
  ||| Audit: logs the reason.
  AbortAuthenticated  : AuditEvidence -> ValidBastionTransition Authenticated Closed

  ||| ChannelOpen -> Closed (disconnect with unconfirmed channel).
  ||| Audit: logs the reason and pending channel info.
  AbortChannelOpen    : AuditEvidence -> ValidBastionTransition ChannelOpen Closed

---------------------------------------------------------------------------
-- Capability witnesses
---------------------------------------------------------------------------

||| Proof that a session can transfer application data.
||| Only Active sessions can send/receive data.
public export
data CanTransferData : BastionState -> Type where
  ActiveCanTransfer : CanTransferData Active

||| Proof that a session can open additional channels.
public export
data CanOpenChannel : BastionState -> Type where
  AuthenticatedCanOpen : CanOpenChannel Authenticated
  ActiveCanOpen        : CanOpenChannel Active

||| Proof that a session supports re-keying.
public export
data CanRekey : BastionState -> Type where
  ActiveCanRekey : CanRekey Active

---------------------------------------------------------------------------
-- Impossibility proofs
---------------------------------------------------------------------------

||| Cannot leave the Closed state — it is terminal.
public export
closedIsTerminal : ValidBastionTransition Closed s -> Void
closedIsTerminal _ impossible

||| Cannot skip from Connected directly to Authenticated.
||| Authentication must be preceded by key exchange.
public export
cannotSkipKeyExchange : ValidBastionTransition Connected Authenticated -> Void
cannotSkipKeyExchange _ impossible

||| Cannot skip from Connected directly to Active.
||| A session must pass through key exchange, authentication, and
||| channel setup before data can flow.
public export
cannotSkipToActive : ValidBastionTransition Connected Active -> Void
cannotSkipToActive _ impossible

||| Cannot transfer data from Connected, before key exchange.
public export
cannotTransferBeforeAuth : CanTransferData Connected -> Void
cannotTransferBeforeAuth _ impossible

||| Cannot transfer data after key exchange but before authentication.
public export
cannotTransferDuringKex : CanTransferData KeyExchanged -> Void
cannotTransferDuringKex _ impossible

||| Cannot transfer data after authentication but before a channel is active.
public export
cannotTransferDuringAuth : CanTransferData Authenticated -> Void
cannotTransferDuringAuth _ impossible

||| Cannot go backwards from Authenticated to Connected.
public export
cannotGoBackToConnected : ValidBastionTransition Authenticated Connected -> Void
cannotGoBackToConnected _ impossible

||| Cannot go backwards from Active to KeyExchanged.
public export
cannotGoBackToKex : ValidBastionTransition Active KeyExchanged -> Void
cannotGoBackToKex _ impossible

---------------------------------------------------------------------------
-- Transition validation
---------------------------------------------------------------------------

||| Check whether a bastion session state transition is valid.
||| Note: this returns a Bool, not a ValidBastionTransition (which would
||| need an AuditEvidence record).
||| The FFI layer uses this for stateless transition table queries.
public export
validateBastionTransition : (from : BastionState) -> (to : BastionState) -> Bool
validateBastionTransition Connected     KeyExchanged  = True
validateBastionTransition KeyExchanged  Authenticated = True
validateBastionTransition Authenticated ChannelOpen   = True
validateBastionTransition ChannelOpen   Active        = True
validateBastionTransition Active        Active        = True  -- rekey / data / additional channel
validateBastionTransition Active        Closed        = True
validateBastionTransition Connected     Closed        = True
validateBastionTransition KeyExchanged  Closed        = True
validateBastionTransition Authenticated Closed        = True
validateBastionTransition ChannelOpen   Closed        = True
validateBastionTransition _             _             = False

||| The check accepts every transition that ValidBastionTransition allows.
public export
validateAcceptsValid : ValidBastionTransition from to -> validateBastionTransition from to = True
validateAcceptsValid (KexDone _)            = Refl
validateAcceptsValid (AuthSuccess _)        = Refl
validateAcceptsValid (FirstChannelOpened _) = Refl
validateAcceptsValid (ChannelConfirmed _)   = Refl
validateAcceptsValid (Rekey _)              = Refl
validateAcceptsValid (AdditionalChannel _)  = Refl
validateAcceptsValid (DataTransferred _)    = Refl
validateAcceptsValid (GracefulDisconnect _) = Refl
validateAcceptsValid (AbortConnected _)     = Refl
validateAcceptsValid (AbortKeyExchanged _)  = Refl
validateAcceptsValid (AbortAuthenticated _) = Refl
validateAcceptsValid (AbortChannelOpen _)   = Refl

---------------------------------------------------------------------------
-- Audit trail composition
---------------------------------------------------------------------------

||| A sequence of valid transitions from one state to another, each with its
||| audit record.
public export
data AuditTrail : BastionState -> BastionState -> Type where
  ||| Empty trail — session is in its current state.
  Here : AuditTrail s s
  ||| Extend the trail with one validated, audited transition.
  Step : ValidBastionTransition s1 s2 -> AuditTrail s2 s3 -> AuditTrail s1 s3

||| A complete session audit trail starts Connected and ends Closed.
public export
CompleteAuditTrail : Type
CompleteAuditTrail = AuditTrail Connected Closed

||| The given state occurs somewhere in the trail.
public export
data Visits : BastionState -> AuditTrail a b -> Type where
  ||| It is the state the trail starts in.
  Now   : {0 t : AuditTrail a b} -> Visits a t
  ||| It occurs after the first step.
  Later : {0 step : ValidBastionTransition a mid} -> {0 rest : AuditTrail mid b}
       -> Visits st rest -> Visits st (Step step rest)

||| No trail leads from Closed to Active.
public export
closedStaysClosed : AuditTrail Closed Active -> Void
closedStaysClosed (Step t _) = closedIsTerminal t

||| Every trail from KeyExchanged to Active passes through Authenticated.
public export
activeNeedsAuth : (t : AuditTrail KeyExchanged Active) -> Visits Authenticated t
activeNeedsAuth (Step (AuthSuccess _) _)          = Later Now
activeNeedsAuth (Step (AbortKeyExchanged _) rest) = void (closedStaysClosed rest)

||| Every trail from Connected to Active passes through key exchange and
||| through authentication.
public export
activeNeedsKexAndAuth : (t : AuditTrail Connected Active)
                     -> (Visits KeyExchanged t, Visits Authenticated t)
activeNeedsKexAndAuth (Step (KexDone _) rest)        = (Later Now, Later (activeNeedsAuth rest))
activeNeedsKexAndAuth (Step (AbortConnected _) rest) = void (closedStaysClosed rest)

-- ============================================================================
-- BastionState (6 constructors, tags 0-5)
-- ============================================================================

||| The number that stands for a BastionState across the C interface.
public export
bastionStateToTag : BastionState -> Bits8
bastionStateToTag Connected = 0
bastionStateToTag KeyExchanged = 1
bastionStateToTag Authenticated = 2
bastionStateToTag ChannelOpen = 3
bastionStateToTag Active = 4
bastionStateToTag Closed = 5

||| Read the number back; an unknown one gives Nothing.
public export
tagToBastionState : Bits8 -> Maybe BastionState
tagToBastionState 0 = Just Connected
tagToBastionState 1 = Just KeyExchanged
tagToBastionState 2 = Just Authenticated
tagToBastionState 3 = Just ChannelOpen
tagToBastionState 4 = Just Active
tagToBastionState 5 = Just Closed
tagToBastionState _ = Nothing

||| Reading back an encoded BastionState gives the one you started with.
public export
bastionStateRoundtrip : (x : BastionState) -> tagToBastionState (bastionStateToTag x) = Just x
bastionStateRoundtrip Connected = Refl
bastionStateRoundtrip KeyExchanged = Refl
bastionStateRoundtrip Authenticated = Refl
bastionStateRoundtrip ChannelOpen = Refl
bastionStateRoundtrip Active = Refl
bastionStateRoundtrip Closed = Refl
