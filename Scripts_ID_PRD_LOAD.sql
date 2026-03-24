USE [MESGLOBAL_2026_test];
GO

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

IF OBJECT_ID('[config].[ProfileMast_KeyMap]', 'U') IS NULL
BEGIN
    CREATE TABLE [config].[ProfileMast_KeyMap]
    (
        RequestedSiteCode   CHAR(2)      NOT NULL,
        SourceProfileMastID SMALLINT     NOT NULL,
        TargetProfileMastID SMALLINT     NOT NULL,
        Code                NVARCHAR(6)  NOT NULL,
        Description         NVARCHAR(64) NOT NULL,
        ModifiedBy          SMALLINT     NOT NULL,
        ModifiedOn          DATETIME     NOT NULL
    );
END
GO

IF OBJECT_ID('tempdb..#ToInsert', 'U') IS NOT NULL
    DROP TABLE #ToInsert;
GO

DECLARE @MaxID INT;

SELECT @MaxID = ISNULL(MAX(ProfileMastID), 0)
FROM [dbo].[ProfileMast];

;WITH Src AS
(
    SELECT
          S.ProfileMastID AS SourceProfileMastID
        , S.Code
        , S.Description
        , S.ModifiedBy
        , S.ModifiedOn
    FROM [MESSUR].[dbo].[ProfileMast] S
),
DataWithConflict AS
(
    SELECT
          S.SourceProfileMastID
        , S.Code
        , S.Description
        , S.ModifiedBy
        , S.ModifiedOn
        , CASE
              WHEN EXISTS
              (
                  SELECT 1
                  FROM [dbo].[ProfileMast] T
                  WHERE T.Code = S.Code
              )
              THEN 1 ELSE 0
          END AS HasCodeConflict
        , CASE
              WHEN EXISTS
              (
                  SELECT 1
                  FROM [dbo].[ProfileMast] T
                  WHERE T.Description = S.Description
              )
              THEN 1 ELSE 0
          END AS HasDescriptionConflict
        , CASE
              WHEN EXISTS
              (
                  SELECT 1
                  FROM [dbo].[ProfileMast] T
                  WHERE T.ProfileMastID = S.SourceProfileMastID
                    AND T.Code <> S.Code
              )
              THEN 1 ELSE 0
          END AS HasIDConflict
    FROM Src S
),
FinalData AS
(
    SELECT
          SourceProfileMastID
        , Code
        , Description
        , ModifiedBy
        , ModifiedOn
        , HasCodeConflict
        , HasDescriptionConflict
        , HasIDConflict
        , CASE
              WHEN HasCodeConflict = 1 OR HasDescriptionConflict = 1 THEN NULL
              WHEN HasIDConflict = 1
                   THEN @MaxID + ROW_NUMBER() OVER (ORDER BY SourceProfileMastID, Code)
              ELSE SourceProfileMastID
          END AS TargetProfileMastID
    FROM DataWithConflict
)
SELECT
      CAST(SourceProfileMastID AS SMALLINT) AS SourceProfileMastID
    , CAST(TargetProfileMastID AS SMALLINT) AS TargetProfileMastID
    , Code
    , Description
    , ModifiedBy
    , ModifiedOn
    , HasIDConflict
INTO #ToInsert
FROM FinalData
WHERE HasCodeConflict = 0
  AND HasDescriptionConflict = 0;
GO

SET IDENTITY_INSERT [dbo].[ProfileMast] ON;

INSERT INTO [dbo].[ProfileMast]
(
      [ProfileMastID]
    , [Code]
    , [Description]
    , [ModifiedBy]
    , [ModifiedOn]
)
SELECT
      T.TargetProfileMastID
    , T.Code
    , T.Description
    , T.ModifiedBy
    , T.ModifiedOn
FROM #ToInsert T;

SET IDENTITY_INSERT [dbo].[ProfileMast] OFF;
GO

INSERT INTO [config].[ProfileMast_KeyMap]
(
      RequestedSiteCode
    , SourceProfileMastID
    , TargetProfileMastID
    , Code
    , Description
    , ModifiedBy
    , ModifiedOn
)
SELECT
      V.RequestedSiteCode
    , T.SourceProfileMastID
    , T.TargetProfileMastID
    , T.Code
    , T.Description
    , T.ModifiedBy
    , T.ModifiedOn
FROM #ToInsert T
CROSS JOIN (VALUES ('ID')) V(RequestedSiteCode)
WHERE T.HasIDConflict = 1;
GO


----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
IF OBJECT_ID('[config].[UserMast_KeyMap]', 'U') IS NULL
BEGIN
    CREATE TABLE [config].[UserMast_KeyMap]
    (
        RequestedSiteCode CHAR(2)       NOT NULL,
        SourceUserID      SMALLINT      NOT NULL,
        TargetUserID      SMALLINT      NOT NULL,
        UserLoginName     NVARCHAR(16)  NOT NULL,
        UserName          NVARCHAR(50)  NULL,
        SourceProfileMastID SMALLINT    NOT NULL,
        TargetProfileMastID SMALLINT    NOT NULL,
        ModifiedBy        SMALLINT      NOT NULL,
        ModifiedOn        DATETIME      NOT NULL
    );
END
GO

IF OBJECT_ID('tempdb..#ToInsert', 'U') IS NOT NULL
    DROP TABLE #ToInsert;
GO

DECLARE @MaxUserID INT;

SELECT @MaxUserID = ISNULL(MAX(UserID), 0)
FROM [dbo].[UserMast];

;WITH Src AS
(
    SELECT
          S.UserID AS SourceUserID
        , S.UserLoginName
        , S.UserName
        , S.ProfileMastID AS SourceProfileMastID
        , ISNULL(PKM.TargetProfileMastID, S.ProfileMastID) AS TargetProfileMastID
        , S.PwdCurrent
        , S.PwdPrevious
        , S.CreatedBy
        , S.CreatedOn
        , S.AuditKey
        , S.ActiveStatusID
        , S.ModifiedOn
        , S.ModifiedBy
        , S.AccessToHistory
    FROM [MESSUR].[dbo].[UserMast] S
    LEFT JOIN [config].[ProfileMast_KeyMap] PKM
        ON PKM.RequestedSiteCode = 'ID'
       AND PKM.SourceProfileMastID = S.ProfileMastID
),
DataWithConflict AS
(
    SELECT
          S.SourceUserID
        , S.UserLoginName
        , S.UserName
        , S.SourceProfileMastID
        , S.TargetProfileMastID
        , S.PwdCurrent
        , S.PwdPrevious
        , S.CreatedBy
        , S.CreatedOn
        , S.AuditKey
        , S.ActiveStatusID
        , S.ModifiedOn
        , S.ModifiedBy
        , S.AccessToHistory
        , CASE
              WHEN EXISTS
              (
                  SELECT 1
                  FROM [dbo].[UserMast] T
                  WHERE T.UserLoginName = S.UserLoginName
              )
              THEN 1 ELSE 0
          END AS HasLoginConflict
        , CASE
              WHEN EXISTS
              (
                  SELECT 1
                  FROM [dbo].[UserMast] T
                  WHERE T.UserID = S.SourceUserID
                    AND T.UserLoginName <> S.UserLoginName
              )
              THEN 1 ELSE 0
          END AS HasIDConflict
        , CASE
              WHEN NOT EXISTS
              (
                  SELECT 1
                  FROM [dbo].[ProfileMast] P
                  WHERE P.ProfileMastID = S.TargetProfileMastID
              )
              THEN 1 ELSE 0
          END AS MissingProfileMast
    FROM Src S
),
FinalData AS
(
    SELECT
          SourceUserID
        , UserLoginName
        , UserName
        , SourceProfileMastID
        , TargetProfileMastID
        , PwdCurrent
        , PwdPrevious
        , CreatedBy
        , CreatedOn
        , AuditKey
        , ActiveStatusID
        , ModifiedOn
        , ModifiedBy
        , AccessToHistory
        , HasLoginConflict
        , HasIDConflict
        , MissingProfileMast
        , CASE
              WHEN HasLoginConflict = 1 OR MissingProfileMast = 1 THEN NULL
              WHEN HasIDConflict = 1
                   THEN @MaxUserID + ROW_NUMBER() OVER (ORDER BY SourceUserID, UserLoginName)
              ELSE SourceUserID
          END AS TargetUserID
    FROM DataWithConflict
)
SELECT
      CAST(SourceUserID AS SMALLINT) AS SourceUserID
    , CAST(TargetUserID AS SMALLINT) AS TargetUserID
    , UserLoginName
    , UserName
    , CAST(SourceProfileMastID AS SMALLINT) AS SourceProfileMastID
    , CAST(TargetProfileMastID AS SMALLINT) AS TargetProfileMastID
    , PwdCurrent
    , PwdPrevious
    , CreatedBy
    , CreatedOn
    , AuditKey
    , ActiveStatusID
    , ModifiedOn
    , ModifiedBy
    , AccessToHistory
    , HasIDConflict
INTO #ToInsert
FROM FinalData
WHERE HasLoginConflict = 0
  AND MissingProfileMast = 0;
GO

SET IDENTITY_INSERT [dbo].[UserMast] ON;

INSERT INTO [dbo].[UserMast]
(
      [UserID]
    , [UserLoginName]
    , [UserName]
    , [ProfileMastID]
    , [PwdCurrent]
    , [PwdPrevious]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
    , [AccessToHistory]
)
SELECT
      T.TargetUserID
    , T.UserLoginName
    , T.UserName
    , T.TargetProfileMastID
    , T.PwdCurrent
    , T.PwdPrevious
    , T.CreatedBy
    , T.CreatedOn
    , T.AuditKey
    , T.ActiveStatusID
    , T.ModifiedOn
    , T.ModifiedBy
    , T.AccessToHistory
FROM #ToInsert T;

SET IDENTITY_INSERT [dbo].[UserMast] OFF;
GO

INSERT INTO [config].[UserMast_KeyMap]
(
      RequestedSiteCode
    , SourceUserID
    , TargetUserID
    , UserLoginName
    , UserName
    , SourceProfileMastID
    , TargetProfileMastID
    , ModifiedBy
    , ModifiedOn
)
SELECT
      'ID'
    , T.SourceUserID
    , T.TargetUserID
    , T.UserLoginName
    , T.UserName
    , T.SourceProfileMastID
    , T.TargetProfileMastID
    , T.ModifiedBy
    , T.ModifiedOn
FROM #ToInsert T
WHERE T.HasIDConflict = 1;
GO

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
),
Src AS
(
    SELECT
        SL.SiteCode,
        S.[FlexitagID],
        S.[FlexitagCode],
        S.[CreatedBy],
        S.[CreatedOn],
        S.[AuditKey],
        S.[ActiveStatusID],
        S.[ModifiedOn],
        S.[ModifiedBy],
        ROW_NUMBER() OVER
        (
            PARTITION BY
                SL.SiteCode,
                S.[FlexitagID]
            ORDER BY
                S.[ModifiedOn] DESC,
                S.[CreatedOn] DESC,
                S.[FlexitagID]
        ) AS rn
    FROM MESSUR.dbo.FlexitagMast S
    CROSS JOIN SiteList SL
)
INSERT INTO dbo.FlexitagMast
(
    [SiteCode],
    [FlexitagID],
    [FlexitagCode],
    [CreatedBy],
    [CreatedOn],
    [AuditKey],
    [ActiveStatusID],
    [ModifiedOn],
    [ModifiedBy]
)
SELECT
    S.[SiteCode],
    S.[FlexitagID],
    S.[FlexitagCode],
    S.[CreatedBy],
    S.[CreatedOn],
    S.[AuditKey],
    S.[ActiveStatusID],
    S.[ModifiedOn],
    S.[ModifiedBy]
FROM Src S
WHERE S.rn = 1
  AND NOT EXISTS
  (
      SELECT 1
      FROM dbo.FlexitagMast T
      WHERE T.[SiteCode]   = S.[SiteCode]
        AND T.[FlexitagID] = S.[FlexitagID]
  )
  AND NOT EXISTS
  (
      SELECT 1
      FROM dbo.FlexitagMast T
      WHERE T.[SiteCode]     = S.[SiteCode]
        AND T.[FlexitagCode] = S.[FlexitagCode]
  );
GO
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO dbo.AttribMast 
(
      [SiteCode]
    , [AttribCode]
    , [AttribDescShort]
    , [AttribDescLong]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
)
SELECT
      SL.SiteCode
    , [AttribCode]
    , [AttribDescShort]
    , [AttribDescLong]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
FROM MESSUR.dbo.AttribMast S
CROSS JOIN SiteList SL;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------


;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO dbo.[BrdcastGrpMast] 
(
      [SiteCode]
    , [BrdcastGrpCode]
    , [BrdcastGrpName]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
)
SELECT 
      SL.SiteCode
    , [BrdcastGrpCode]
    , [BrdcastGrpName]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
FROM MESSUR.dbo.BrdcastGrpMast S
CROSS JOIN SiteList SL;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO [dbo].[ChartParameters]
(
      [SiteCode]
    , [GraphType]
    , [GraphMode]
    , [NoOfSamples]
    , [ControlBGColor]
    , [GridLineColor]
    , [GridBGColor]
    , [AvgUCLineColor]
    , [AvgURLineColor]
    , [AvgLCLineColor]
    , [AvgLRLineColor]
    , [AvgTargetLineColor]
    , [LineColor]
    , [PassColor]
    , [ControlColor]
    , [RejectColor]
    , [LegendsColor]
    , [SDUCLineColor]
    , [SDURLineColor]
    , [SDTargetLineColor]
    , [SpecRefColor]
    , [SampleDelayColor]
    , [CallOutBGColor]
    , [CallOutFGColor]
    , [BarThickness]
    , [FollowUpColor]
    , [NotTestedColor]
    , [FontName]
    , [FontSize]
    , [TrendColor]
    , [TrendTextColor]
    , [AuditKey]
    , [ModifiedOn]
    , [ModifiedBy]
)
SELECT
      SL.SiteCode
    , [GraphType]
    , [GraphMode]
    , [NoOfSamples]
    , [ControlBGColor]
    , [GridLineColor]
    , [GridBGColor]
    , [AvgUCLineColor]
    , [AvgURLineColor]
    , [AvgLCLineColor]
    , [AvgLRLineColor]
    , [AvgTargetLineColor]
    , [LineColor]
    , [PassColor]
    , [ControlColor]
    , [RejectColor]
    , [LegendsColor]
    , [SDUCLineColor]
    , [SDURLineColor]
    , [SDTargetLineColor]
    , [SpecRefColor]
    , [SampleDelayColor]
    , [CallOutBGColor]
    , [CallOutFGColor]
    , [BarThickness]
    , [FollowUpColor]
    , [NotTestedColor]
    , [FontName]
    , [FontSize]
    , [TrendColor]
    , [TrendTextColor]
    , [AuditKey]
    , [ModifiedOn]
    , [ModifiedBy]
FROM MESSUR.dbo.ChartParameters S
CROSS JOIN SiteList SL;
			
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO [dbo].[CorrectionMast]
(
      [SiteCode]
    , [CorrectionCode]
    , [CorrectionDescription]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
    , [ProcessCode]
)
SELECT
      SL.SiteCode
    , [CorrectionCode]
    , [CorrectionDescription]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
    , [ProcessCode]
FROM MESSUR.dbo.[CorrectionMast] S
CROSS JOIN SiteList SL;
		   
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO [dbo].[DefectMast]
(
      [SiteCode]
    , [DefectCode]
    , [DefectDescription]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
)
SELECT
      SL.SiteCode
    , [DefectCode]
    , [DefectDescription]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
FROM MESSUR.dbo.DefectMast S
CROSS JOIN SiteList SL;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------


SET IDENTITY_INSERT dbo.[EmployeeMast] ON;

;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO [dbo].[EmployeeMast]
(
      [SiteCode]
    , [EmployeeID]
    , [EmployeeCode]
    , [EmployeeName]
    , [PwdCurrent]
    , [PwdPrevious]
    , [Maintenance]
    , [ProdTech]
    , [QA]
    , [ShiftManager]
    , [Operator]
    , [MaterialHandler]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
)
SELECT
      SL.SiteCode
    , [EmployeeID]
    , [EmployeeCode]
    , [EmployeeName]
    , [PwdCurrent]
    , [PwdPrevious]
    , [Maintenance]
    , [ProdTech]
    , [QA]
    , [ShiftManager]
    , [Operator]
    , [MaterialHandler]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
FROM MESSUR.dbo.[EmployeeMast] S
CROSS JOIN SiteList SL
WHERE EmployeeID IN
(
    SELECT E.EmployeeID
    FROM MESSUR.dbo.EmployeeMast E
    LEFT JOIN
    (
        SELECT employeeid, MAX(modifiedon) AS lastlogin
        FROM MESSUR.dbo.eventdtllogon
        WHERE modifiedon > GETDATE() - 180
        GROUP BY employeeid
    ) L ON E.EmployeeID = L.EmployeeID
    WHERE L.lastlogin IS NOT NULL
      AND E.ActiveStatusID = 1
);

SET IDENTITY_INSERT dbo.[EmployeeMast] OFF;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO [dbo].[LabMast]
(
      [SiteCode]
    , [LabCode]
    , [LabName]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
)
SELECT
      SL.SiteCode
    , [LabCode]
    , [LabName]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
FROM MESSUR.dbo.[LabMast] S
CROSS JOIN SiteList SL;
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO dbo.PkgTypeMast
(
      [SiteCode]
    , [PkgTypeCode]
    , [PkgTypeName]
    , [InternalLabelTypeCode]
    , [InternalLabelTypeQty]
    , [IntermediateLabelTypeCode]
    , [IntermediateLabelTypeQty]
    , [PalletCapLabelTypeCode]
    , [PalletCapLabelTypeQty]
    , [CopiesForWorkCenter]
    , [PkgTypeIdentification]
    , [PrintByDefault]
    , [AuditKey]
    , [VariationAllowedPercent]
    , [PercOfMinSampleReqd]
    , [CreatedBy]
    , [CreatedOn]
    , [ModifiedBy]
    , [ModifiedOn]
)
SELECT
      SL.SiteCode
    , [PkgTypeCode]
    , [PkgTypeName]
    , [InternalLabelTypeCode]
    , [InternalLabelTypeQty]
    , [IntermediateLabelTypeCode]
    , [IntermediateLabelTypeQty]
    , [PalletCapLabelTypeCode]
    , [PalletCapLabelTypeQty]
    , [CopiesForWorkCenter]
    , [PkgTypeIdentification]
    , [PrintByDefault]
    , [AuditKey]
    , [VariationAllowedPercent]
    , [PercOfMinSampleReqd]
    , [CreatedBy]
    , [CreatedOn]
    , [ModifiedBy]
    , [ModifiedOn]
FROM MESSUR.dbo.PkgTypeMast S
CROSS JOIN SiteList SL
WHERE PkgTypeCode IN (1,3);

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO dbo.ReasonMast
(
      [SiteCode]
    , [ReasonCode]
    , [ReasonDescShort]
    , [ReasonDescLong]
    , [ReasonFlag]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
    , [ReasonCatCode]
)
SELECT
      SL.SiteCode
    , [ReasonCode]
    , [ReasonDescShort]
    , [ReasonDescLong]
    , [ReasonFlag]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
    , [ReasonCatCode]
FROM MESSUR.dbo.ReasonMast S
CROSS JOIN SiteList SL
WHERE [ActiveStatusID] = 1;

UPDATE [dbo].[ReasonMast] SET ReasonCatCode = 6 WHERE SiteCode IN ('ID','IC') AND ReasonCatCode = 15;
UPDATE [dbo].[ReasonMast] SET ReasonCatCode = 7 WHERE SiteCode IN ('ID','IC') AND ReasonCatCode = 16;
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

SET IDENTITY_INSERT dbo.DownTimeReasonFaultCorrectionLink ON;

;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO dbo.DownTimeReasonFaultCorrectionLink
(
      [SiteCode]
    , [Id]
    , [ReasonCode]
    , [FaultCode]
    , [CorrectionCode]
    , [CreatedOn]
    , [CreatedBy]
    , [ModifiedOn]
    , [ModifiedBy]
    , [AuditKey]
    , [ActiveStatusId]
)
SELECT
      SL.SiteCode
    , [Id]
    , [ReasonCode]
    , [FaultCode]
    , [CorrectionCode]
    , [CreatedOn]
    , [CreatedBy]
    , [ModifiedOn]
    , [ModifiedBy]
    , [AuditKey]
    , [ActiveStatusId]
FROM MESSUR.dbo.DownTimeReasonFaultCorrectionLink S
CROSS JOIN SiteList SL
WHERE [ActiveStatusId] = 1;

SET IDENTITY_INSERT dbo.DownTimeReasonFaultCorrectionLink OFF;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

DECLARE @MaxPriority INT;

SELECT @MaxPriority = ISNULL(MAX(ExperiencePriorityLevel), 0)
FROM dbo.SkillMast;

INSERT INTO dbo.SkillMast
(
    SkillCode,
    SkillName,
    ExperiencePriorityLevel,
    MLONPasswordRequired,
    CreatedBy,
    CreatedOn,
    AuditKey,
    ModifiedOn,
    ModifiedBy
)
SELECT
    s.SkillCode,
    s.SkillName,
    @MaxPriority + ROW_NUMBER() OVER (ORDER BY s.SkillName) AS ExperiencePriorityLevel,
    s.MLONPasswordRequired,
    s.CreatedBy,
    s.CreatedOn,
    s.AuditKey,
    s.ModifiedOn,
    s.ModifiedBy
FROM MESSUR.dbo.SkillMast s
LEFT JOIN dbo.SkillMast t
    ON t.SkillName = s.SkillName
WHERE t.SkillName IS NULL;


update dbo.SkillMast set ExperiencePriorityLevel =11 where ExperiencePriorityLevel =2;


----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
INSERT INTO [dbo].[ProcessMast]
(
      [ProcessCode]
    , [ProcessDesc]
    , [EffPercentMax]
    , [EffPercentMin]
    , [WastagePercent]
    , [RequireAuthorizationForDiscrepantPallet]
    , [Stk]
    , [Bin]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
)
SELECT
      S.[ProcessCode]
    , S.[ProcessDesc]
    , S.[EffPercentMax]
    , S.[EffPercentMin]
    , S.[WastagePercent]
    , S.[RequireAuthorizationForDiscrepantPallet]
    , S.[Stk]
    , S.[Bin]
    , S.[CreatedBy]
    , S.[CreatedOn]
    , S.[AuditKey]
    , S.[ActiveStatusID]
    , S.[ModifiedOn]
    , S.[ModifiedBy]
FROM [MESSUR].[dbo].[ProcessMast] S
WHERE NOT EXISTS
(
    SELECT 1
    FROM [dbo].[ProcessMast] T
    WHERE T.[ProcessCode] = S.[ProcessCode]
);		   
		   

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
--dependent on table "dbo.ProcessMast", column 'ProcessCode' which is not yet migrated.later migrated by Zsombor and worked.
;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO [dbo].[FormulaMast]
(
      [SiteCode]
    , [ProcessCode]
    , [FormulaCode]
    , [FormulaDesc]
    , [DefaultAgedToTargetFactor]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
)
SELECT
      SL.SiteCode
    , [ProcessCode]
    , [FormulaCode]
    , [FormulaDesc]
    , [DefaultAgedToTargetFactor]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
FROM MESSUR.dbo.[FormulaMast] S
CROSS JOIN SiteList SL;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
--records from Indonesia skipped for skillcode 'Opr' (operator) as there exists separate entry for operator with processcode in Thailand data .First i tried to replace values of skillcode 'Opr' (ID) to 'Ope' (TH) , then the errors started coming on duplicates  on combination of processcode and skillcode combination as they already exist .
--This results in skipping 13 rows that are available in Indonesia , but not migrated .
--select * from MESSUR.dbo.[ProcessSkills] IDN
--left JOIN dbo.[ProcessSkills] TH
--on IDN.ProcessCode = TH.ProcessCode
--where IDN.SkillCode = 'Opr'
--and TH.ProcessCode IS NULL
--DO we need to migrate these additional 13 records as well
-- So i added additonal entry in parent table for record with skillcode 'Opr' and later migrated the records 

INSERT INTO [dbo].[ProcessSkills]
(
    [ProcessCode],
    [SkillCode],
    [CreatedBy],
    [CreatedOn],
    [ModifiedOn]
)
SELECT
    S.[ProcessCode],
    CASE 
        WHEN S.[SkillCode] = 'Opr' THEN 'Ope'
        ELSE S.[SkillCode]
    END AS [SkillCode],
    S.[CreatedBy],
    S.[CreatedOn],
    S.[ModifiedOn]
FROM MESSUR.dbo.[ProcessSkills] S
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.[ProcessSkills] T
    WHERE T.[ProcessCode] = S.[ProcessCode]
      AND T.[SkillCode] = CASE 
                             WHEN S.[SkillCode] = 'Opr' THEN 'Ope'
                             ELSE S.[SkillCode]
                          END
);
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
 SET IDENTITY_INSERT [dbo].[ProfileFeatureMast] ON;

    INSERT INTO [dbo].[ProfileFeatureMast]
    (
          [ProfileFeatureMastID]
        , [FeatureMastID]
        , [ProfileMastID]
        , [ParentId]
        , [SortOrder]
        , [AddData]
        , [ModifyData]
        , [DeleteData]
        , [ViewData]
        , [PrintData]
        , [ColumnA]
        , [ColumnB]
        , [ModifiedBy]
        , [ModifiedOn]
    )
    SELECT
          S.[ProfileFeatureMastID]
        , S.[FeatureMastID]
        , S.[ProfileMastID]
        , S.[ParentId]
        , S.[SortOrder]
        , S.[AddData]
        , S.[ModifyData]
        , S.[DeleteData]
        , S.[ViewData]
        , S.[PrintData]
        , S.[ColumnA]
        , S.[ColumnB]
        , S.[ModifiedBy]
        , S.[ModifiedOn]
    FROM [MESSUR].[dbo].[ProfileFeatureMast] S
    WHERE NOT EXISTS
    (
        SELECT 1
        FROM [dbo].[ProfileFeatureMast] T
        WHERE T.[ProfileFeatureMastID] = S.[ProfileFeatureMastID]
    );

    SET IDENTITY_INSERT [dbo].[ProfileFeatureMast] OFF;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO [dbo].[QualParamMast]
(
      [SiteCode]
    , [QualParamCode]
    , [QualParamDesc]
    , [UOMGroupID]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
)
SELECT
      SL.SiteCode
    , [QualParamCode]
    , [QualParamDesc]
    , [UOMGroupID]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
FROM [MESSUR].[dbo].[QualParamMast] S
CROSS JOIN SiteList SL;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
--depends on table [SiteMast] , but data was not availble in the table sitemast , so inserted data from mesglobal first.

insert into [dbo].[SiteMast]
([SiteCode]
      ,[SiteID]
      ,[SiteName]
      ,[AddressLine1]
      ,[AddressLine2]
      ,[City]
      ,[State]
      ,[Zip]
      ,[Country]
      ,[CreatedBy]
      ,[CreatedOn]
      ,[AuditKey]
      ,[ActiveStatusID]
      ,[ModifiedOn]
      ,[ModifiedBy]
	  )

select [SiteCode]
      ,[SiteID]
      ,[SiteName]
      ,[AddressLine1]
      ,[AddressLine2]
      ,[City]
      ,[State]
      ,[Zip]
      ,[Country]
      ,[CreatedBy]
      ,[CreatedOn]
      ,[AuditKey]
      ,'0' as [ActiveStatusID]
      ,[ModifiedOn]
      ,[ModifiedBy]
	  from [MESGLOBAL].[dbo].[SiteMast]
	  where SiteCode <>'TH';
	  
	 
--update [dbo].[SiteMast] set [ActiveStatusID] = 0 where SiteCode <>'TH';
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO [dbo].[ShiftMast]
(
      [SiteCode]
    , [ShiftCode]
    , [ShiftName]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [ModifiedOn]
    , [ModifiedBy]
)
SELECT
      SL.SiteCode
    , S.[ShiftCode]
    , S.[ShiftName]
    , S.[CreatedBy]
    , S.[CreatedOn]
    , S.[AuditKey]
    , S.[ModifiedOn]
    , S.[ModifiedBy]
FROM [MESSUR].[dbo].[ShiftMast] S
CROSS JOIN SiteList SL;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO [dbo].[SiteLOBMast]
(
      [SiteCode]
    , [LOBCode]
    , [ModifiedOn]
)
SELECT
      SL.SiteCode
    , S.[LOBCode]
    , S.[ModifiedOn]
FROM [MESSUR].[dbo].[SiteLOBMast] S
CROSS JOIN SiteList SL;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO dbo.SiteUserMast
(
      SiteCode
    , UserID
    , ModifiedOn
)
SELECT
      SL.SiteCode
    , KM.TargetUserID
    , S.ModifiedOn
FROM MESSUR.dbo.SiteUserMast S
CROSS JOIN SiteList SL
INNER JOIN [config].[UserMast_KeyMap] KM
    ON KM.SourceUserID = S.UserID
   AND KM.RequestedSiteCode = SL.SiteCode
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.SiteUserMast T
    WHERE T.SiteCode = SL.SiteCode
      AND T.UserID   = KM.TargetUserID
);
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

SET IDENTITY_INSERT [dbo].[TerminalMast] ON;

;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO [dbo].[TerminalMast]
(
      [SiteCode]
    , [TerminalID]
    , [WindowsWorkstation]
    , [TerminalDescription]
    , [TerminalType]
    , [LabCode]
    , [CreatedBy]
    , [CreatedOn]
    , [AuditKey]
    , [QTMId]
    , [ShowQTMResults]
    , [PortNumberWeightGuage]
    , [PortNumberLaserMike]
    , [PortNumberLengthGuage]
    , [PortNumberThicknessGuage]
    , [PortNumberZumbach]
    , [PortNumberATG]
    , [PortNumberZumbachUSYS]
    , [PortNumberANDBalance]
    , [PortNumberSlideGuage]
    , [PortNumberMPC]
    , [ActiveStatusID]
    , [ModifiedOn]
    , [ModifiedBy]
    , [PalletStationDefaultScreen]
    , [Version]
    , [LastLoggedOnTime]
    , [PatchNumber]
    , [SampleToTest]
    , [LabelFolder]
)
SELECT
      SL.SiteCode
    , S.[TerminalID]
    , S.[WindowsWorkstation]
    , S.[TerminalDescription]
    , S.[TerminalType]
    , S.[LabCode]
    , S.[CreatedBy]
    , S.[CreatedOn]
    , S.[AuditKey]
    , S.[QTMId]
    , S.[ShowQTMResults]
    , S.[PortNumberWeightGuage]
    , S.[PortNumberLaserMike]
    , S.[PortNumberLengthGuage]
    , S.[PortNumberThicknessGuage]
    , S.[PortNumberZumbach]
    , S.[PortNumberATG]
    , S.[PortNumberZumbachUSYS]
    , S.[PortNumberANDBalance]
    , S.[PortNumberSlideGuage]
    , S.[PortNumberMPC]
    , S.[ActiveStatusID]
    , S.[ModifiedOn]
    , S.[ModifiedBy]
    , S.[PalletStationDefaultScreen]
    , S.[Version]
    , S.[LastLoggedOnTime]
    , S.[PatchNumber]
    , S.[SampleToTest]
    , S.[LabelFolder]
FROM [MESSUR].[dbo].[TerminalMast] S
CROSS JOIN SiteList SL
WHERE S.[LastLoggedOnTime] > GETDATE() - 180
  AND NOT EXISTS
  (
      SELECT 1
      FROM [dbo].[TerminalMast] T
      WHERE T.[SiteCode] = SL.SiteCode
        AND
        (
               T.[TerminalID] = S.[TerminalID]
            OR T.[WindowsWorkstation] = S.[WindowsWorkstation]
        )
  );

SET IDENTITY_INSERT [dbo].[TerminalMast] OFF;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
)
INSERT INTO [dbo].[TestMast]
(
      [SiteCode]
    , [TestCode]
    , [TestDescShort]
    , [TestDescLong]
    , [TestDescLong2]
    , [QualParamCode]
    , [AttribCode]
    , [IsTestRequired]
    , [FollowupSampleLogic]
    , [TestClassification]
    , [NumberOfDecimals]
    , [DefaultLabTestType]
    , [DefaultDisplayOnChart]
    , [DefaultTrendNum]
    , [DefaultChartType]
    , [DefaultCertifyTest]
    , [TestDocObjID]
    , [TrendSide]
    , [DataFromDeviceId]
    , [CVTestCode]
    , [CreatedBy]
    , [CreatedOn]
    , [ModifiedOn]
    , [AuditKey]
    , [ActiveStatusID]
    , [ModifiedBy]
)
SELECT
      SL.SiteCode
    , S.[TestCode]
    , S.[TestDescShort]
    , S.[TestDescLong]
    , S.[TestDescLong2]
    , S.[QualParamCode]
    , S.[AttribCode]
    , S.[IsTestRequired]
    , S.[FollowupSampleLogic]
    , S.[TestClassification]
    , S.[NumberOfDecimals]
    , S.[DefaultLabTestType]
    , S.[DefaultDisplayOnChart]
    , S.[DefaultTrendNum]
    , S.[DefaultChartType]
    , S.[DefaultCertifyTest]
    , S.[TestDocObjID]
    , S.[TrendSide]
    , S.[DataFromDeviceId]
    , S.[CVTestCode]
    , S.[CreatedBy]
    , S.[CreatedOn]
    , S.[ModifiedOn]
    , S.[AuditKey]
    , S.[ActiveStatusID]
    , S.[ModifiedBy]
FROM [MESSUR].[dbo].[TestMast] S
CROSS JOIN SiteList SL;

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
USE[MESGLOBAL_2026_test] ;
GO

IF OBJECT_ID('tempdb..#SrcItemPkgHierarchy') IS NOT NULL
    DROP TABLE #SrcItemPkgHierarchy;
GO

;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
),
SrcRaw AS
(
    SELECT
          SL.SiteCode
        , ISNULL(ICM.SAP_code_new, S.itemcode) AS itemcode
        , S.PkgTypeCode
        , S.SubPkgTypeCode
        , S.SubPkgUnitCount
        , S.StdWeightGross
        , S.StdWeightNet
        , S.StdTowUsed
        , S.UOMCodeWeight
        , S.VariationAllowedPercent
        , S.ClosedAt
        , ISNULL(S.PrePrintLabel, 0) AS PrePrintLabel
        , ISNULL(S.SkipInternalLabels, 0) AS SkipInternalLabels
        , S.CreatedBy
        , S.CreatedOn
        , S.ModifiedOn
        , ISNULL(S.ModifiedBy, 1) AS ModifiedBy
        , ISNULL(S.SkipIntermediateLabels, 1) AS SkipIntermediateLabels
        , S.IntermediateLevelCount
        , S.PercOfMinSampleReqd
        , S.VariationAllowedPercentMin
        , ROW_NUMBER() OVER
          (
              PARTITION BY
                    SL.SiteCode
                  , ISNULL(ICM.SAP_code_new, S.itemcode)
                  , S.PkgTypeCode
              ORDER BY
                    CASE WHEN S.SubPkgTypeCode IS NULL THEN 0 ELSE 1 END
                  , S.ModifiedOn DESC
                  , S.CreatedOn DESC
          ) AS rn_pk
        , ROW_NUMBER() OVER
          (
              PARTITION BY
                    SL.SiteCode
                  , ISNULL(ICM.SAP_code_new, S.itemcode)
                  , S.SubPkgTypeCode
              ORDER BY
                    S.PkgTypeCode
                  , S.ModifiedOn DESC
                  , S.CreatedOn DESC
          ) AS rn_uk2
    FROM MESSUR.dbo.ItemPkgHierarchy S
    CROSS JOIN SiteList SL
    LEFT JOIN config.ItemCodeMapping ICM
        ON S.itemcode = ICM.FS_code_old
),
SrcFiltered AS
(
    SELECT *
    FROM SrcRaw
    WHERE rn_pk = 1
      AND
      (
          SubPkgTypeCode IS NULL
          OR rn_uk2 = 1
      )
)
SELECT
      S.SiteCode
    , S.itemcode
    , S.PkgTypeCode
    , S.SubPkgTypeCode
    , S.SubPkgUnitCount
    , S.StdWeightGross
    , S.StdWeightNet
    , S.StdTowUsed
    , S.UOMCodeWeight
    , S.VariationAllowedPercent
    , S.ClosedAt
    , S.PrePrintLabel
    , S.SkipInternalLabels
    , S.CreatedBy
    , S.CreatedOn
    , S.ModifiedOn
    , S.ModifiedBy
    , S.SkipIntermediateLabels
    , S.IntermediateLevelCount
    , S.PercOfMinSampleReqd
    , S.VariationAllowedPercentMin
INTO #SrcItemPkgHierarchy
FROM SrcFiltered S
WHERE EXISTS
(
    SELECT 1
    FROM dbo.ItemMast IM
    WHERE IM.SiteCode = S.SiteCode
      AND IM.itemcode = S.itemcode
)
AND EXISTS
(
    SELECT 1
    FROM dbo.PkgTypeMast PT
    WHERE PT.SiteCode = S.SiteCode
      AND PT.PkgTypeCode = S.PkgTypeCode
)
AND
(
    S.UOMCodeWeight IS NULL
    OR EXISTS
    (
        SELECT 1
        FROM dbo.UOMMast U
        WHERE U.UOMCode = S.UOMCodeWeight
    )
)
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.ItemPkgHierarchy T
    WHERE T.SiteCode = S.SiteCode
      AND T.itemcode = S.itemcode
      AND T.PkgTypeCode = S.PkgTypeCode
);
GO

/* Insert rows without SubPkgTypeCode first */
INSERT INTO dbo.ItemPkgHierarchy
(
      SiteCode
    , itemcode
    , PkgTypeCode
    , SubPkgTypeCode
    , SubPkgUnitCount
    , StdWeightGross
    , StdWeightNet
    , StdTowUsed
    , UOMCodeWeight
    , VariationAllowedPercent
    , ClosedAt
    , PrePrintLabel
    , SkipInternalLabels
    , CreatedBy
    , CreatedOn
    , ModifiedOn
    , ModifiedBy
    , SkipIntermediateLabels
    , IntermediateLevelCount
    , PercOfMinSampleReqd
    , VariationAllowedPercentMin
)
SELECT
      S.SiteCode
    , S.itemcode
    , S.PkgTypeCode
    , S.SubPkgTypeCode
    , S.SubPkgUnitCount
    , S.StdWeightGross
    , S.StdWeightNet
    , S.StdTowUsed
    , S.UOMCodeWeight
    , S.VariationAllowedPercent
    , S.ClosedAt
    , S.PrePrintLabel
    , S.SkipInternalLabels
    , S.CreatedBy
    , S.CreatedOn
    , S.ModifiedOn
    , S.ModifiedBy
    , S.SkipIntermediateLabels
    , S.IntermediateLevelCount
    , S.PercOfMinSampleReqd
    , S.VariationAllowedPercentMin
FROM #SrcItemPkgHierarchy S
WHERE S.SubPkgTypeCode IS NULL;
GO

/* Insert rows with SubPkgTypeCode only when parent pkg row exists */
INSERT INTO dbo.ItemPkgHierarchy
(
      SiteCode
    , itemcode
    , PkgTypeCode
    , SubPkgTypeCode
    , SubPkgUnitCount
    , StdWeightGross
    , StdWeightNet
    , StdTowUsed
    , UOMCodeWeight
    , VariationAllowedPercent
    , ClosedAt
    , PrePrintLabel
    , SkipInternalLabels
    , CreatedBy
    , CreatedOn
    , ModifiedOn
    , ModifiedBy
    , SkipIntermediateLabels
    , IntermediateLevelCount
    , PercOfMinSampleReqd
    , VariationAllowedPercentMin
)
SELECT
      S.SiteCode
    , S.itemcode
    , S.PkgTypeCode
    , S.SubPkgTypeCode
    , S.SubPkgUnitCount
    , S.StdWeightGross
    , S.StdWeightNet
    , S.StdTowUsed
    , S.UOMCodeWeight
    , S.VariationAllowedPercent
    , S.ClosedAt
    , S.PrePrintLabel
    , S.SkipInternalLabels
    , S.CreatedBy
    , S.CreatedOn
    , S.ModifiedOn
    , S.ModifiedBy
    , S.SkipIntermediateLabels
    , S.IntermediateLevelCount
    , S.PercOfMinSampleReqd
    , S.VariationAllowedPercentMin
FROM #SrcItemPkgHierarchy S
WHERE S.SubPkgTypeCode IS NOT NULL
AND EXISTS
(
    SELECT 1
    FROM dbo.ItemPkgHierarchy P
    WHERE P.SiteCode = S.SiteCode
      AND P.itemcode = S.itemcode
      AND P.PkgTypeCode = S.SubPkgTypeCode
)
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.ItemPkgHierarchy T
    WHERE T.SiteCode = S.SiteCode
      AND T.itemcode = S.itemcode
      AND T.PkgTypeCode = S.PkgTypeCode
);
GO
 



