-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
--
-- BGPABI.Transitions: Valid BGP FSM state transitions and capability proofs.
--
-- The BGP-4 FSM (RFC 4271 Section 8) has 6 states:
--
--   Idle --ManualStart/AutoStart--> Connect --TcpOk--> OpenSent
--     ^        |      ^               |                    |
--     |   ConnRetry   |          TcpFail              BGPOpenRx
--     |        v      |               v                    v
--     +---  Connect  Active        Active              OpenConfirm
--     |                                                    |
--     |                                              KeepAliveMsg
--     |                                                    v
--     +------- any error/stop -------- Established <-------+
--
-- Every arrow has exactly one ValidBGPTransition constructor.
-- transitionValid proves that BGP.FSM.transition follows this relation.

module BGPABI.Transitions

import Data.Maybe
import BGP.FSM
import BGPABI.Layout

%default total

---------------------------------------------------------------------------
-- ValidBGPTransition: exhaustive enumeration of legal state transitions.
---------------------------------------------------------------------------

||| Proof witness that a BGP FSM state transition is valid per RFC 4271.
public export
data ValidBGPTransition : BGPState -> BGPState -> Type where
  -- From Idle
  ||| Idle -> Connect (ManualStart or AutomaticStart).
  IdleToConnect      : ValidBGPTransition Idle Connect

  -- From Connect
  ||| Connect -> OpenSent (TCP connection succeeded).
  ConnectToOpenSent  : ValidBGPTransition Connect OpenSent
  ||| Connect -> Active (TCP connection failed).
  ConnectToActive    : ValidBGPTransition Connect Active
  ||| Connect -> OpenConfirm (BGP OPEN received during connect).
  ConnectToOpenConf  : ValidBGPTransition Connect OpenConfirm
  ||| Connect -> Idle (error or ManualStop).
  ConnectToIdle      : ValidBGPTransition Connect Idle

  -- From Active
  ||| Active -> Connect (connect retry timer expired).
  ActiveToConnect    : ValidBGPTransition Active Connect
  ||| Active -> OpenSent (TCP connection succeeded).
  ActiveToOpenSent   : ValidBGPTransition Active OpenSent
  ||| Active -> OpenConfirm (BGP OPEN received).
  ActiveToOpenConf   : ValidBGPTransition Active OpenConfirm
  ||| Active -> Idle (error or ManualStop).
  ActiveToIdle       : ValidBGPTransition Active Idle

  -- From OpenSent
  ||| OpenSent -> OpenConfirm (BGP OPEN received and valid).
  OpenSentToOpenConf : ValidBGPTransition OpenSent OpenConfirm
  ||| OpenSent -> Active (TCP connection fails).
  OpenSentToActive   : ValidBGPTransition OpenSent Active
  ||| OpenSent -> Idle (error, ManualStop, or HoldTimerExpires).
  OpenSentToIdle     : ValidBGPTransition OpenSent Idle

  -- From OpenConfirm
  ||| OpenConfirm -> Established (KeepAliveMsg received).
  OpenConfToEstab    : ValidBGPTransition OpenConfirm Established
  ||| OpenConfirm -> OpenConfirm (KeepaliveTimerExpires, send keepalive).
  OpenConfToOpenConf : ValidBGPTransition OpenConfirm OpenConfirm
  ||| OpenConfirm -> Idle (error, ManualStop, or HoldTimerExpires).
  OpenConfToIdle     : ValidBGPTransition OpenConfirm Idle

  -- From Established
  ||| Established -> Established (KeepAliveMsg, UpdateMsg, KeepaliveTimerExpires).
  EstabToEstab       : ValidBGPTransition Established Established
  ||| Established -> Idle (error, ManualStop, HoldTimerExpires, NotifMsg).
  EstabToIdle        : ValidBGPTransition Established Idle

---------------------------------------------------------------------------
-- Capability witnesses
---------------------------------------------------------------------------

||| Proof that a BGP session can exchange UPDATE messages.
||| Only the Established state allows route exchange.
public export
data CanExchangeRoutes : BGPState -> Type where
  EstablishedCanExchange : CanExchangeRoutes Established

||| Proof that a BGP session can send KEEPALIVE messages.
||| Requires OpenConfirm or Established state.
public export
data CanSendKeepalive : BGPState -> Type where
  OpenConfCanKeepalive : CanSendKeepalive OpenConfirm
  EstabCanKeepalive    : CanSendKeepalive Established

||| Proof that a BGP session can initiate a TCP connection.
||| Requires Idle or Connect state.
public export
data CanInitiateTcp : BGPState -> Type where
  IdleCanInitiate    : CanInitiateTcp Idle
  ConnectCanInitiate : CanInitiateTcp Connect
  ActiveCanInitiate  : CanInitiateTcp Active

---------------------------------------------------------------------------
-- Impossibility proofs
---------------------------------------------------------------------------

||| Cannot exchange routes from Idle.
public export
idleCannotExchange : CanExchangeRoutes Idle -> Void
idleCannotExchange _ impossible

||| Cannot exchange routes from Connect.
public export
connectCannotExchange : CanExchangeRoutes Connect -> Void
connectCannotExchange _ impossible

||| Cannot exchange routes from Active.
public export
activeCannotExchange : CanExchangeRoutes Active -> Void
activeCannotExchange _ impossible

||| Cannot exchange routes from OpenSent.
public export
openSentCannotExchange : CanExchangeRoutes OpenSent -> Void
openSentCannotExchange _ impossible

||| Cannot exchange routes from OpenConfirm.
public export
openConfirmCannotExchange : CanExchangeRoutes OpenConfirm -> Void
openConfirmCannotExchange _ impossible

||| Cannot transition from Idle directly to Established (must go through FSM).
public export
cannotSkipToEstablished : ValidBGPTransition Idle Established -> Void
cannotSkipToEstablished _ impossible

||| Cannot transition from Idle to OpenSent directly.
public export
cannotSkipToOpenSent : ValidBGPTransition Idle OpenSent -> Void
cannotSkipToOpenSent _ impossible

||| Cannot transition from Established to Connect.
public export
cannotEstabToConnect : ValidBGPTransition Established Connect -> Void
cannotEstabToConnect _ impossible

||| Cannot transition from Established to Active.
public export
cannotEstabToActive : ValidBGPTransition Established Active -> Void
cannotEstabToActive _ impossible

---------------------------------------------------------------------------
-- Decidability: runtime decision procedures for capabilities.
---------------------------------------------------------------------------

||| Decide at runtime whether a given state permits route exchange.
public export
canExchangeRoutes : (s : BGPState) -> Dec (CanExchangeRoutes s)
canExchangeRoutes Idle        = No idleCannotExchange
canExchangeRoutes Connect     = No connectCannotExchange
canExchangeRoutes Active      = No activeCannotExchange
canExchangeRoutes OpenSent    = No openSentCannotExchange
canExchangeRoutes OpenConfirm = No openConfirmCannotExchange
canExchangeRoutes Established = Yes EstablishedCanExchange

---------------------------------------------------------------------------
-- Transition validation
---------------------------------------------------------------------------

||| Check whether a BGP state transition is valid.
public export
validateBGPTransition : (from : BGPState) -> (to : BGPState)
                     -> Maybe (ValidBGPTransition from to)
validateBGPTransition Idle        Connect     = Just IdleToConnect
validateBGPTransition Connect     OpenSent    = Just ConnectToOpenSent
validateBGPTransition Connect     Active      = Just ConnectToActive
validateBGPTransition Connect     OpenConfirm = Just ConnectToOpenConf
validateBGPTransition Connect     Idle        = Just ConnectToIdle
validateBGPTransition Active      Connect     = Just ActiveToConnect
validateBGPTransition Active      OpenSent    = Just ActiveToOpenSent
validateBGPTransition Active      OpenConfirm = Just ActiveToOpenConf
validateBGPTransition Active      Idle        = Just ActiveToIdle
validateBGPTransition OpenSent    OpenConfirm = Just OpenSentToOpenConf
validateBGPTransition OpenSent    Active      = Just OpenSentToActive
validateBGPTransition OpenSent    Idle        = Just OpenSentToIdle
validateBGPTransition OpenConfirm Established = Just OpenConfToEstab
validateBGPTransition OpenConfirm OpenConfirm = Just OpenConfToOpenConf
validateBGPTransition OpenConfirm Idle        = Just OpenConfToIdle
validateBGPTransition Established Established = Just EstabToEstab
validateBGPTransition Established Idle        = Just EstabToIdle
validateBGPTransition _           _           = Nothing

||| validateBGPTransition finds a witness for every pair that ValidBGPTransition allows.
public export
validateBGPTransitionComplete : ValidBGPTransition from to -> isJust (validateBGPTransition from to) = True
validateBGPTransitionComplete IdleToConnect      = Refl
validateBGPTransitionComplete ConnectToOpenSent  = Refl
validateBGPTransitionComplete ConnectToActive    = Refl
validateBGPTransitionComplete ConnectToOpenConf  = Refl
validateBGPTransitionComplete ConnectToIdle      = Refl
validateBGPTransitionComplete ActiveToConnect    = Refl
validateBGPTransitionComplete ActiveToOpenSent   = Refl
validateBGPTransitionComplete ActiveToOpenConf   = Refl
validateBGPTransitionComplete ActiveToIdle       = Refl
validateBGPTransitionComplete OpenSentToOpenConf = Refl
validateBGPTransitionComplete OpenSentToActive   = Refl
validateBGPTransitionComplete OpenSentToIdle     = Refl
validateBGPTransitionComplete OpenConfToEstab    = Refl
validateBGPTransitionComplete OpenConfToOpenConf = Refl
validateBGPTransitionComplete OpenConfToIdle     = Refl
validateBGPTransitionComplete EstabToEstab       = Refl
validateBGPTransitionComplete EstabToIdle        = Refl

---------------------------------------------------------------------------
-- The FSM follows the relation
---------------------------------------------------------------------------

||| For every state and event, BGP.FSM.transition either stays where it is
||| or makes a move that ValidBGPTransition allows. It stays put in Idle for
||| every event except the two start events, and in Connect when the connect
||| retry timer expires.
public export
transitionValid : (s : BGPState) -> (e : BGPEvent)
               -> Either ((transition s e).newState = s)
                         (ValidBGPTransition s (transition s e).newState)
transitionValid Idle        ManualStart              = Right IdleToConnect
transitionValid Idle        ManualStop               = Left Refl
transitionValid Idle        AutomaticStart           = Right IdleToConnect
transitionValid Idle        ConnectRetryTimerExpires = Left Refl
transitionValid Idle        HoldTimerExpires         = Left Refl
transitionValid Idle        KeepaliveTimerExpires    = Left Refl
transitionValid Idle        DelayOpenTimerExpires    = Left Refl
transitionValid Idle        TcpConnectionValid       = Left Refl
transitionValid Idle        TcpCRAcked               = Left Refl
transitionValid Idle        TcpConnectionConfirmed   = Left Refl
transitionValid Idle        TcpConnectionFails       = Left Refl
transitionValid Idle        BGPOpenReceived          = Left Refl
transitionValid Idle        BGPHeaderErr             = Left Refl
transitionValid Idle        BGPOpenMsgErr            = Left Refl
transitionValid Idle        NotifMsgVerErr           = Left Refl
transitionValid Idle        NotifMsg                 = Left Refl
transitionValid Idle        KeepAliveMsg             = Left Refl
transitionValid Idle        UpdateMsg                = Left Refl
transitionValid Idle        UpdateMsgErr             = Left Refl
transitionValid Connect     ManualStart              = Right ConnectToIdle
transitionValid Connect     ManualStop               = Right ConnectToIdle
transitionValid Connect     AutomaticStart           = Right ConnectToIdle
transitionValid Connect     ConnectRetryTimerExpires = Left Refl
transitionValid Connect     HoldTimerExpires         = Right ConnectToIdle
transitionValid Connect     KeepaliveTimerExpires    = Right ConnectToIdle
transitionValid Connect     DelayOpenTimerExpires    = Right ConnectToIdle
transitionValid Connect     TcpConnectionValid       = Right ConnectToIdle
transitionValid Connect     TcpCRAcked               = Right ConnectToOpenSent
transitionValid Connect     TcpConnectionConfirmed   = Right ConnectToOpenSent
transitionValid Connect     TcpConnectionFails       = Right ConnectToActive
transitionValid Connect     BGPOpenReceived          = Right ConnectToOpenConf
transitionValid Connect     BGPHeaderErr             = Right ConnectToIdle
transitionValid Connect     BGPOpenMsgErr            = Right ConnectToIdle
transitionValid Connect     NotifMsgVerErr           = Right ConnectToIdle
transitionValid Connect     NotifMsg                 = Right ConnectToIdle
transitionValid Connect     KeepAliveMsg             = Right ConnectToIdle
transitionValid Connect     UpdateMsg                = Right ConnectToIdle
transitionValid Connect     UpdateMsgErr             = Right ConnectToIdle
transitionValid Active      ManualStart              = Right ActiveToIdle
transitionValid Active      ManualStop               = Right ActiveToIdle
transitionValid Active      AutomaticStart           = Right ActiveToIdle
transitionValid Active      ConnectRetryTimerExpires = Right ActiveToConnect
transitionValid Active      HoldTimerExpires         = Right ActiveToIdle
transitionValid Active      KeepaliveTimerExpires    = Right ActiveToIdle
transitionValid Active      DelayOpenTimerExpires    = Right ActiveToIdle
transitionValid Active      TcpConnectionValid       = Right ActiveToIdle
transitionValid Active      TcpCRAcked               = Right ActiveToOpenSent
transitionValid Active      TcpConnectionConfirmed   = Right ActiveToOpenSent
transitionValid Active      TcpConnectionFails       = Right ActiveToIdle
transitionValid Active      BGPOpenReceived          = Right ActiveToOpenConf
transitionValid Active      BGPHeaderErr             = Right ActiveToIdle
transitionValid Active      BGPOpenMsgErr            = Right ActiveToIdle
transitionValid Active      NotifMsgVerErr           = Right ActiveToIdle
transitionValid Active      NotifMsg                 = Right ActiveToIdle
transitionValid Active      KeepAliveMsg             = Right ActiveToIdle
transitionValid Active      UpdateMsg                = Right ActiveToIdle
transitionValid Active      UpdateMsgErr             = Right ActiveToIdle
transitionValid OpenSent    ManualStart              = Right OpenSentToIdle
transitionValid OpenSent    ManualStop               = Right OpenSentToIdle
transitionValid OpenSent    AutomaticStart           = Right OpenSentToIdle
transitionValid OpenSent    ConnectRetryTimerExpires = Right OpenSentToIdle
transitionValid OpenSent    HoldTimerExpires         = Right OpenSentToIdle
transitionValid OpenSent    KeepaliveTimerExpires    = Right OpenSentToIdle
transitionValid OpenSent    DelayOpenTimerExpires    = Right OpenSentToIdle
transitionValid OpenSent    TcpConnectionValid       = Right OpenSentToIdle
transitionValid OpenSent    TcpCRAcked               = Right OpenSentToIdle
transitionValid OpenSent    TcpConnectionConfirmed   = Right OpenSentToIdle
transitionValid OpenSent    TcpConnectionFails       = Right OpenSentToActive
transitionValid OpenSent    BGPOpenReceived          = Right OpenSentToOpenConf
transitionValid OpenSent    BGPHeaderErr             = Right OpenSentToIdle
transitionValid OpenSent    BGPOpenMsgErr            = Right OpenSentToIdle
transitionValid OpenSent    NotifMsgVerErr           = Right OpenSentToIdle
transitionValid OpenSent    NotifMsg                 = Right OpenSentToIdle
transitionValid OpenSent    KeepAliveMsg             = Right OpenSentToIdle
transitionValid OpenSent    UpdateMsg                = Right OpenSentToIdle
transitionValid OpenSent    UpdateMsgErr             = Right OpenSentToIdle
transitionValid OpenConfirm ManualStart              = Right OpenConfToIdle
transitionValid OpenConfirm ManualStop               = Right OpenConfToIdle
transitionValid OpenConfirm AutomaticStart           = Right OpenConfToIdle
transitionValid OpenConfirm ConnectRetryTimerExpires = Right OpenConfToIdle
transitionValid OpenConfirm HoldTimerExpires         = Right OpenConfToIdle
transitionValid OpenConfirm KeepaliveTimerExpires    = Right OpenConfToOpenConf
transitionValid OpenConfirm DelayOpenTimerExpires    = Right OpenConfToIdle
transitionValid OpenConfirm TcpConnectionValid       = Right OpenConfToIdle
transitionValid OpenConfirm TcpCRAcked               = Right OpenConfToIdle
transitionValid OpenConfirm TcpConnectionConfirmed   = Right OpenConfToIdle
transitionValid OpenConfirm TcpConnectionFails       = Right OpenConfToIdle
transitionValid OpenConfirm BGPOpenReceived          = Right OpenConfToIdle
transitionValid OpenConfirm BGPHeaderErr             = Right OpenConfToIdle
transitionValid OpenConfirm BGPOpenMsgErr            = Right OpenConfToIdle
transitionValid OpenConfirm NotifMsgVerErr           = Right OpenConfToIdle
transitionValid OpenConfirm NotifMsg                 = Right OpenConfToIdle
transitionValid OpenConfirm KeepAliveMsg             = Right OpenConfToEstab
transitionValid OpenConfirm UpdateMsg                = Right OpenConfToIdle
transitionValid OpenConfirm UpdateMsgErr             = Right OpenConfToIdle
transitionValid Established ManualStart              = Right EstabToIdle
transitionValid Established ManualStop               = Right EstabToIdle
transitionValid Established AutomaticStart           = Right EstabToIdle
transitionValid Established ConnectRetryTimerExpires = Right EstabToIdle
transitionValid Established HoldTimerExpires         = Right EstabToIdle
transitionValid Established KeepaliveTimerExpires    = Right EstabToEstab
transitionValid Established DelayOpenTimerExpires    = Right EstabToIdle
transitionValid Established TcpConnectionValid       = Right EstabToIdle
transitionValid Established TcpCRAcked               = Right EstabToIdle
transitionValid Established TcpConnectionConfirmed   = Right EstabToIdle
transitionValid Established TcpConnectionFails       = Right EstabToIdle
transitionValid Established BGPOpenReceived          = Right EstabToIdle
transitionValid Established BGPHeaderErr             = Right EstabToIdle
transitionValid Established BGPOpenMsgErr            = Right EstabToIdle
transitionValid Established NotifMsgVerErr           = Right EstabToIdle
transitionValid Established NotifMsg                 = Right EstabToIdle
transitionValid Established KeepAliveMsg             = Right EstabToEstab
transitionValid Established UpdateMsg                = Right EstabToEstab
transitionValid Established UpdateMsgErr             = Right EstabToIdle
