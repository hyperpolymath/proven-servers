-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
--
-- Syslog Priority Value (RFC 5424 Section 6.2.1)
--
-- The priority value (PRI) is a single integer that encodes both the
-- facility and severity. It is calculated as: facility * 8 + severity.
-- The valid range is 0-191 (24 facilities x 8 severities).
-- This module provides encode and decode; decodePriority rejects numbers
-- above 191. priorityRoundtrip proves that decoding an encoded priority
-- gives it back.

module Syslog.Priority

import Syslog.Facility
import Syslog.Severity
import Data.List
import Data.Nat
import Data.String

%default total

-- ============================================================================
-- Priority value
-- ============================================================================

||| A syslog priority value combining facility and severity.
||| The value is in the range 0-191, encoded as facility * 8 + severity.
public export
record Priority where
  constructor MkPriority
  ||| The facility that generated the message.
  facility : Facility
  ||| The severity of the message.
  severity : Severity

public export
Eq Priority where
  a == b = a.facility == b.facility && a.severity == b.severity

-- ============================================================================
-- Priority encoding
-- ============================================================================

||| Calculate the numeric priority value from a Priority record.
||| Formula: facility_code * 8 + severity_code (RFC 5424 Section 6.2.1).
public export
priorityValue : Priority -> Nat
priorityValue p = facilityCode p.facility * 8 + severityCode p.severity

public export
Show Priority where
  show p = "<" ++ show (priorityValue p) ++ "> "
           ++ show p.facility ++ "." ++ show p.severity

||| The maximum valid priority value (facility=23 * 8 + severity=7 = 191).
public export
maxPriority : Nat
maxPriority = 191

-- ============================================================================
-- Priority decoding
-- ============================================================================

||| Decode a numeric priority value into facility and severity.
||| Returns Nothing if the value exceeds 191 or the facility code is invalid.
public export
decodePriority : Nat -> Maybe Priority
decodePriority n =
  if n > maxPriority then Nothing
  else
    let facCode = divNatNZ n 8 %search
        sevCode = modNatNZ n 8 %search
    in case (facilityFromCode facCode, severityFromCode sevCode) of
         (Just fac, Just sev) => Just (MkPriority fac sev)
         _                    => Nothing

-- ============================================================================
-- Priority construction helpers
-- ============================================================================

||| Create a priority from a facility and severity.
public export
mkPriority : Facility -> Severity -> Priority
mkPriority = MkPriority

||| Format a priority value as the RFC 5424 PRI field: "<N>".
public export
formatPRI : Priority -> String
formatPRI p = "<" ++ show (priorityValue p) ++ ">"

||| Parse a PRI field from a string like "<34>".
||| Returns Nothing if the format is invalid or the value is out of range.
public export
parsePRI : String -> Maybe Priority
parsePRI s =
  let chars = unpack s
  in case chars of
       ('<' :: rest) =>
         case span (/= '>') rest of
           (digits, '>' :: _) =>
             case parsePositive {a=Nat} (pack digits) of
               Just n  => decodePriority n
               Nothing => Nothing
           _ => Nothing
       _ => Nothing

-- ============================================================================
-- Priority classification
-- ============================================================================

||| Whether this priority represents an alarm condition.
||| Delegates to severity's isAlarm check.
public export
isPriorityAlarm : Priority -> Bool
isPriorityAlarm p = isAlarm p.severity

||| Whether this priority represents an error condition.
||| Delegates to severity's isError check.
public export
isPriorityError : Priority -> Bool
isPriorityError p = isError p.severity

||| All possible priority values for a given facility (one per severity).
public export
facilitySeverities : Facility -> List Priority
facilitySeverities fac =
  [ MkPriority fac Emergency
  , MkPriority fac Alert
  , MkPriority fac Critical
  , MkPriority fac Error
  , MkPriority fac Warning
  , MkPriority fac Notice
  , MkPriority fac Informational
  , MkPriority fac Debug
  ]

-- ============================================================================
-- Round trip
-- ============================================================================

||| Decoding the number of a priority gives that priority back, for each of
||| the 24 facilities and 8 severities.
export
priorityRoundtrip : (p : Priority) -> decodePriority (priorityValue p) = Just p
priorityRoundtrip (MkPriority Kern     Emergency    ) = Refl
priorityRoundtrip (MkPriority Kern     Alert        ) = Refl
priorityRoundtrip (MkPriority Kern     Critical     ) = Refl
priorityRoundtrip (MkPriority Kern     Error        ) = Refl
priorityRoundtrip (MkPriority Kern     Warning      ) = Refl
priorityRoundtrip (MkPriority Kern     Notice       ) = Refl
priorityRoundtrip (MkPriority Kern     Informational) = Refl
priorityRoundtrip (MkPriority Kern     Debug        ) = Refl
priorityRoundtrip (MkPriority User     Emergency    ) = Refl
priorityRoundtrip (MkPriority User     Alert        ) = Refl
priorityRoundtrip (MkPriority User     Critical     ) = Refl
priorityRoundtrip (MkPriority User     Error        ) = Refl
priorityRoundtrip (MkPriority User     Warning      ) = Refl
priorityRoundtrip (MkPriority User     Notice       ) = Refl
priorityRoundtrip (MkPriority User     Informational) = Refl
priorityRoundtrip (MkPriority User     Debug        ) = Refl
priorityRoundtrip (MkPriority Mail     Emergency    ) = Refl
priorityRoundtrip (MkPriority Mail     Alert        ) = Refl
priorityRoundtrip (MkPriority Mail     Critical     ) = Refl
priorityRoundtrip (MkPriority Mail     Error        ) = Refl
priorityRoundtrip (MkPriority Mail     Warning      ) = Refl
priorityRoundtrip (MkPriority Mail     Notice       ) = Refl
priorityRoundtrip (MkPriority Mail     Informational) = Refl
priorityRoundtrip (MkPriority Mail     Debug        ) = Refl
priorityRoundtrip (MkPriority Daemon   Emergency    ) = Refl
priorityRoundtrip (MkPriority Daemon   Alert        ) = Refl
priorityRoundtrip (MkPriority Daemon   Critical     ) = Refl
priorityRoundtrip (MkPriority Daemon   Error        ) = Refl
priorityRoundtrip (MkPriority Daemon   Warning      ) = Refl
priorityRoundtrip (MkPriority Daemon   Notice       ) = Refl
priorityRoundtrip (MkPriority Daemon   Informational) = Refl
priorityRoundtrip (MkPriority Daemon   Debug        ) = Refl
priorityRoundtrip (MkPriority Auth     Emergency    ) = Refl
priorityRoundtrip (MkPriority Auth     Alert        ) = Refl
priorityRoundtrip (MkPriority Auth     Critical     ) = Refl
priorityRoundtrip (MkPriority Auth     Error        ) = Refl
priorityRoundtrip (MkPriority Auth     Warning      ) = Refl
priorityRoundtrip (MkPriority Auth     Notice       ) = Refl
priorityRoundtrip (MkPriority Auth     Informational) = Refl
priorityRoundtrip (MkPriority Auth     Debug        ) = Refl
priorityRoundtrip (MkPriority SyslogF  Emergency    ) = Refl
priorityRoundtrip (MkPriority SyslogF  Alert        ) = Refl
priorityRoundtrip (MkPriority SyslogF  Critical     ) = Refl
priorityRoundtrip (MkPriority SyslogF  Error        ) = Refl
priorityRoundtrip (MkPriority SyslogF  Warning      ) = Refl
priorityRoundtrip (MkPriority SyslogF  Notice       ) = Refl
priorityRoundtrip (MkPriority SyslogF  Informational) = Refl
priorityRoundtrip (MkPriority SyslogF  Debug        ) = Refl
priorityRoundtrip (MkPriority LPR      Emergency    ) = Refl
priorityRoundtrip (MkPriority LPR      Alert        ) = Refl
priorityRoundtrip (MkPriority LPR      Critical     ) = Refl
priorityRoundtrip (MkPriority LPR      Error        ) = Refl
priorityRoundtrip (MkPriority LPR      Warning      ) = Refl
priorityRoundtrip (MkPriority LPR      Notice       ) = Refl
priorityRoundtrip (MkPriority LPR      Informational) = Refl
priorityRoundtrip (MkPriority LPR      Debug        ) = Refl
priorityRoundtrip (MkPriority News     Emergency    ) = Refl
priorityRoundtrip (MkPriority News     Alert        ) = Refl
priorityRoundtrip (MkPriority News     Critical     ) = Refl
priorityRoundtrip (MkPriority News     Error        ) = Refl
priorityRoundtrip (MkPriority News     Warning      ) = Refl
priorityRoundtrip (MkPriority News     Notice       ) = Refl
priorityRoundtrip (MkPriority News     Informational) = Refl
priorityRoundtrip (MkPriority News     Debug        ) = Refl
priorityRoundtrip (MkPriority UUCP     Emergency    ) = Refl
priorityRoundtrip (MkPriority UUCP     Alert        ) = Refl
priorityRoundtrip (MkPriority UUCP     Critical     ) = Refl
priorityRoundtrip (MkPriority UUCP     Error        ) = Refl
priorityRoundtrip (MkPriority UUCP     Warning      ) = Refl
priorityRoundtrip (MkPriority UUCP     Notice       ) = Refl
priorityRoundtrip (MkPriority UUCP     Informational) = Refl
priorityRoundtrip (MkPriority UUCP     Debug        ) = Refl
priorityRoundtrip (MkPriority Cron     Emergency    ) = Refl
priorityRoundtrip (MkPriority Cron     Alert        ) = Refl
priorityRoundtrip (MkPriority Cron     Critical     ) = Refl
priorityRoundtrip (MkPriority Cron     Error        ) = Refl
priorityRoundtrip (MkPriority Cron     Warning      ) = Refl
priorityRoundtrip (MkPriority Cron     Notice       ) = Refl
priorityRoundtrip (MkPriority Cron     Informational) = Refl
priorityRoundtrip (MkPriority Cron     Debug        ) = Refl
priorityRoundtrip (MkPriority AuthPriv Emergency    ) = Refl
priorityRoundtrip (MkPriority AuthPriv Alert        ) = Refl
priorityRoundtrip (MkPriority AuthPriv Critical     ) = Refl
priorityRoundtrip (MkPriority AuthPriv Error        ) = Refl
priorityRoundtrip (MkPriority AuthPriv Warning      ) = Refl
priorityRoundtrip (MkPriority AuthPriv Notice       ) = Refl
priorityRoundtrip (MkPriority AuthPriv Informational) = Refl
priorityRoundtrip (MkPriority AuthPriv Debug        ) = Refl
priorityRoundtrip (MkPriority FTP      Emergency    ) = Refl
priorityRoundtrip (MkPriority FTP      Alert        ) = Refl
priorityRoundtrip (MkPriority FTP      Critical     ) = Refl
priorityRoundtrip (MkPriority FTP      Error        ) = Refl
priorityRoundtrip (MkPriority FTP      Warning      ) = Refl
priorityRoundtrip (MkPriority FTP      Notice       ) = Refl
priorityRoundtrip (MkPriority FTP      Informational) = Refl
priorityRoundtrip (MkPriority FTP      Debug        ) = Refl
priorityRoundtrip (MkPriority NTPFac   Emergency    ) = Refl
priorityRoundtrip (MkPriority NTPFac   Alert        ) = Refl
priorityRoundtrip (MkPriority NTPFac   Critical     ) = Refl
priorityRoundtrip (MkPriority NTPFac   Error        ) = Refl
priorityRoundtrip (MkPriority NTPFac   Warning      ) = Refl
priorityRoundtrip (MkPriority NTPFac   Notice       ) = Refl
priorityRoundtrip (MkPriority NTPFac   Informational) = Refl
priorityRoundtrip (MkPriority NTPFac   Debug        ) = Refl
priorityRoundtrip (MkPriority Audit    Emergency    ) = Refl
priorityRoundtrip (MkPriority Audit    Alert        ) = Refl
priorityRoundtrip (MkPriority Audit    Critical     ) = Refl
priorityRoundtrip (MkPriority Audit    Error        ) = Refl
priorityRoundtrip (MkPriority Audit    Warning      ) = Refl
priorityRoundtrip (MkPriority Audit    Notice       ) = Refl
priorityRoundtrip (MkPriority Audit    Informational) = Refl
priorityRoundtrip (MkPriority Audit    Debug        ) = Refl
priorityRoundtrip (MkPriority Alert    Emergency    ) = Refl
priorityRoundtrip (MkPriority Alert    Alert        ) = Refl
priorityRoundtrip (MkPriority Alert    Critical     ) = Refl
priorityRoundtrip (MkPriority Alert    Error        ) = Refl
priorityRoundtrip (MkPriority Alert    Warning      ) = Refl
priorityRoundtrip (MkPriority Alert    Notice       ) = Refl
priorityRoundtrip (MkPriority Alert    Informational) = Refl
priorityRoundtrip (MkPriority Alert    Debug        ) = Refl
priorityRoundtrip (MkPriority Clock    Emergency    ) = Refl
priorityRoundtrip (MkPriority Clock    Alert        ) = Refl
priorityRoundtrip (MkPriority Clock    Critical     ) = Refl
priorityRoundtrip (MkPriority Clock    Error        ) = Refl
priorityRoundtrip (MkPriority Clock    Warning      ) = Refl
priorityRoundtrip (MkPriority Clock    Notice       ) = Refl
priorityRoundtrip (MkPriority Clock    Informational) = Refl
priorityRoundtrip (MkPriority Clock    Debug        ) = Refl
priorityRoundtrip (MkPriority Local0   Emergency    ) = Refl
priorityRoundtrip (MkPriority Local0   Alert        ) = Refl
priorityRoundtrip (MkPriority Local0   Critical     ) = Refl
priorityRoundtrip (MkPriority Local0   Error        ) = Refl
priorityRoundtrip (MkPriority Local0   Warning      ) = Refl
priorityRoundtrip (MkPriority Local0   Notice       ) = Refl
priorityRoundtrip (MkPriority Local0   Informational) = Refl
priorityRoundtrip (MkPriority Local0   Debug        ) = Refl
priorityRoundtrip (MkPriority Local1   Emergency    ) = Refl
priorityRoundtrip (MkPriority Local1   Alert        ) = Refl
priorityRoundtrip (MkPriority Local1   Critical     ) = Refl
priorityRoundtrip (MkPriority Local1   Error        ) = Refl
priorityRoundtrip (MkPriority Local1   Warning      ) = Refl
priorityRoundtrip (MkPriority Local1   Notice       ) = Refl
priorityRoundtrip (MkPriority Local1   Informational) = Refl
priorityRoundtrip (MkPriority Local1   Debug        ) = Refl
priorityRoundtrip (MkPriority Local2   Emergency    ) = Refl
priorityRoundtrip (MkPriority Local2   Alert        ) = Refl
priorityRoundtrip (MkPriority Local2   Critical     ) = Refl
priorityRoundtrip (MkPriority Local2   Error        ) = Refl
priorityRoundtrip (MkPriority Local2   Warning      ) = Refl
priorityRoundtrip (MkPriority Local2   Notice       ) = Refl
priorityRoundtrip (MkPriority Local2   Informational) = Refl
priorityRoundtrip (MkPriority Local2   Debug        ) = Refl
priorityRoundtrip (MkPriority Local3   Emergency    ) = Refl
priorityRoundtrip (MkPriority Local3   Alert        ) = Refl
priorityRoundtrip (MkPriority Local3   Critical     ) = Refl
priorityRoundtrip (MkPriority Local3   Error        ) = Refl
priorityRoundtrip (MkPriority Local3   Warning      ) = Refl
priorityRoundtrip (MkPriority Local3   Notice       ) = Refl
priorityRoundtrip (MkPriority Local3   Informational) = Refl
priorityRoundtrip (MkPriority Local3   Debug        ) = Refl
priorityRoundtrip (MkPriority Local4   Emergency    ) = Refl
priorityRoundtrip (MkPriority Local4   Alert        ) = Refl
priorityRoundtrip (MkPriority Local4   Critical     ) = Refl
priorityRoundtrip (MkPriority Local4   Error        ) = Refl
priorityRoundtrip (MkPriority Local4   Warning      ) = Refl
priorityRoundtrip (MkPriority Local4   Notice       ) = Refl
priorityRoundtrip (MkPriority Local4   Informational) = Refl
priorityRoundtrip (MkPriority Local4   Debug        ) = Refl
priorityRoundtrip (MkPriority Local5   Emergency    ) = Refl
priorityRoundtrip (MkPriority Local5   Alert        ) = Refl
priorityRoundtrip (MkPriority Local5   Critical     ) = Refl
priorityRoundtrip (MkPriority Local5   Error        ) = Refl
priorityRoundtrip (MkPriority Local5   Warning      ) = Refl
priorityRoundtrip (MkPriority Local5   Notice       ) = Refl
priorityRoundtrip (MkPriority Local5   Informational) = Refl
priorityRoundtrip (MkPriority Local5   Debug        ) = Refl
priorityRoundtrip (MkPriority Local6   Emergency    ) = Refl
priorityRoundtrip (MkPriority Local6   Alert        ) = Refl
priorityRoundtrip (MkPriority Local6   Critical     ) = Refl
priorityRoundtrip (MkPriority Local6   Error        ) = Refl
priorityRoundtrip (MkPriority Local6   Warning      ) = Refl
priorityRoundtrip (MkPriority Local6   Notice       ) = Refl
priorityRoundtrip (MkPriority Local6   Informational) = Refl
priorityRoundtrip (MkPriority Local6   Debug        ) = Refl
priorityRoundtrip (MkPriority Local7   Emergency    ) = Refl
priorityRoundtrip (MkPriority Local7   Alert        ) = Refl
priorityRoundtrip (MkPriority Local7   Critical     ) = Refl
priorityRoundtrip (MkPriority Local7   Error        ) = Refl
priorityRoundtrip (MkPriority Local7   Warning      ) = Refl
priorityRoundtrip (MkPriority Local7   Notice       ) = Refl
priorityRoundtrip (MkPriority Local7   Informational) = Refl
priorityRoundtrip (MkPriority Local7   Debug        ) = Refl
