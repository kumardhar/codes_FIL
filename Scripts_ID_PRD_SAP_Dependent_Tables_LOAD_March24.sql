
use [MESGLOBAL_2026_test];
GO

/* =====================================================================================================================
   1. CertFormatMast
===================================================================================================================== */
SET IDENTITY_INSERT dbo.CertFormatMast ON;

;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
),
Src AS
(
    SELECT
        S.[Id],
        SL.SiteCode,
        S.[itemcode] AS LegacyItemCode,
        S.[CustCode] AS LegacyCustCode,
        ISNULL(ICM.[SAP_code_new], S.[itemcode])       AS [itemcode],
        ISNULL(CM.[SAP_Customer_Number], S.[CustCode]) AS [CustCode],
        S.[ReportFileName],
        S.[CreatedBy],
        S.[CreatedOn],
        S.[ModifiedOn],
        S.[ModifiedBy]
    FROM MESSUR.dbo.CertFormatMast S
    CROSS JOIN SiteList SL
    LEFT JOIN config.ItemCodeMapping ICM
        ON S.itemcode = ICM.FS_code_old
    LEFT JOIN config.SapCustomerMapping CM
        ON S.CustCode = CM.Legacy_Customer_Number
),
Filtered AS
(
    SELECT
        S.*,
        ROW_NUMBER() OVER
        (
            PARTITION BY S.[Id], S.[SiteCode]
            ORDER BY
                S.[Id],
                S.[itemcode],
                S.[CustCode],
                S.[ReportFileName]
        ) AS rn_pk,
        ROW_NUMBER() OVER
        (
            PARTITION BY
                S.[SiteCode],
                S.[itemcode],
                S.[CustCode],
                S.[ReportFileName]
            ORDER BY
                S.[Id]
        ) AS rn_uk
    FROM Src S
    WHERE EXISTS
    (
        SELECT 1
        FROM dbo.CustMast C
        WHERE C.SiteCode = S.SiteCode
          AND C.CustCode = S.CustCode
    )
    AND EXISTS
    (
        SELECT 1
        FROM dbo.ProdWIPMast P
        WHERE P.SiteCode = S.SiteCode
          AND P.itemcode = S.itemcode
    )
)
INSERT INTO dbo.CertFormatMast
(
    [Id],
    [SiteCode],
    [itemcode],
    [CustCode],
    [ReportFileName],
    [CreatedBy],
    [CreatedOn],
    [ModifiedOn],
    [ModifiedBy]
)
SELECT
    F.[Id],
    F.[SiteCode],
    F.[itemcode],
    F.[CustCode],
    F.[ReportFileName],
    F.[CreatedBy],
    F.[CreatedOn],
    F.[ModifiedOn],
    F.[ModifiedBy]
FROM Filtered F
WHERE F.rn_pk = 1
  AND F.rn_uk = 1
  AND NOT EXISTS
  (
      SELECT 1
      FROM dbo.CertFormatMast T
      WHERE T.[Id] = F.[Id]
        AND T.[SiteCode] = F.[SiteCode]
  )
  AND NOT EXISTS
  (
      SELECT 1
      FROM dbo.CertFormatMast T
      WHERE T.[SiteCode]       = F.[SiteCode]
        AND T.[itemcode]       = F.[itemcode]
        AND T.[CustCode]       = F.[CustCode]
        AND T.[ReportFileName] = F.[ReportFileName]
  );

SET IDENTITY_INSERT dbo.CertFormatMast OFF;
GO
/* =====================================================================================================================
   2. CustComplaint8DHdr
===================================================================================================================== */
SET IDENTITY_INSERT dbo.CustComplaint8DHdr ON;

;WITH SiteList AS
(
    SELECT 'ID' AS SiteCode
    UNION ALL
    SELECT 'IC' AS SiteCode
),
Src AS
(
    SELECT
        SL.SiteCode AS [SiteCode],
        S.[ComplaintID],
        S.[CustCode] AS LegacyCustCode,
        S.[itemcode] AS LegacyItemCode,
        ISNULL(CM.[SAP_Customer_Number], S.[CustCode]) AS [CustCode],
        S.[ReceivedDate],
        ISNULL(ICM.[SAP_code_new], S.[itemcode]) AS [itemcode],
        S.[Quantity],
        S.[QtyWasted],
        S.[DefectCode],
        S.[RespondTo],
        S.[CustRefNumber],
        S.[IssueCredit],
        S.[CreditValue],
        CASE
            WHEN S.[CreditAuthorizedBy] IS NULL THEN 36
            WHEN EXISTS
            (
                SELECT 1
                FROM dbo.EmployeeMast E
                WHERE E.SiteCode = SL.SiteCode
                  AND E.EmployeeID = S.[CreditAuthorizedBy]
            ) THEN S.[CreditAuthorizedBy]
            ELSE 36
        END AS [CreditAuthorizedBy],
        S.[CreditAuthorizationDate],
        S.[FinalResponse],
        CASE
            WHEN S.[FinalResponseBy] IS NULL THEN 36
            WHEN EXISTS
            (
                SELECT 1
                FROM dbo.EmployeeMast E
                WHERE E.SiteCode = SL.SiteCode
                  AND E.EmployeeID = S.[FinalResponseBy]
            ) THEN S.[FinalResponseBy]
            ELSE 36
        END AS [FinalResponseBy],
        S.[FinalResponseDate],
        S.[ComplaintStatus],
        S.[CriticalLevel],
        S.[Validity],
        S.[PkgTypeCode],
        S.[PkgNumFrom],
        S.[PkgNumTo],
        S.[RespondEmail],
        S.[RespondPhone],
        S.[CustItemCode],
        S.[ResponseDueDate],
        36 AS [CreatedBy],
        S.[CreatedOn],
        36 AS [ModifiedBy],
        S.[ModifiedOn]
    FROM MESSUR.dbo.CustComplaint8DHdr S
    CROSS JOIN SiteList SL
    LEFT JOIN config.ItemCodeMapping ICM
        ON S.itemcode = ICM.FS_code_old
    LEFT JOIN config.SapCustomerMapping CM
        ON S.CustCode = CM.Legacy_Customer_Number
),
Filtered AS
(
    SELECT
        S.*,
        ROW_NUMBER() OVER
        (
            PARTITION BY S.SiteCode, S.ComplaintID
            ORDER BY
                S.ModifiedOn DESC,
                S.CreatedOn DESC,
                S.ComplaintID
        ) AS rn_pk
    FROM Src S
    WHERE EXISTS
    (
        SELECT 1
        FROM dbo.CustMast C
        WHERE C.SiteCode = S.SiteCode
          AND C.CustCode = S.CustCode
    )
    AND EXISTS
    (
        SELECT 1
        FROM dbo.ProdWIPMast P
        WHERE P.SiteCode = S.SiteCode
          AND P.itemcode = S.itemcode
    )
    AND EXISTS
    (
        SELECT 1
        FROM dbo.DefectMast D
        WHERE D.SiteCode = S.SiteCode
          AND D.DefectCode = S.DefectCode
    )
)
INSERT INTO dbo.CustComplaint8DHdr
(
    [SiteCode],
    [ComplaintID],
    [CustCode],
    [ReceivedDate],
    [itemcode],
    [Quantity],
    [QtyWasted],
    [DefectCode],
    [RespondTo],
    [CustRefNumber],
    [IssueCredit],
    [CreditValue],
    [CreditAuthorizedBy],
    [CreditAuthorizationDate],
    [FinalResponse],
    [FinalResponseBy],
    [FinalResponseDate],
    [ComplaintStatus],
    [CriticalLevel],
    [Validity],
    [PkgTypeCode],
    [PkgNumFrom],
    [PkgNumTo],
    [RespondEmail],
    [RespondPhone],
    [CustItemCode],
    [ResponseDueDate],
    [CreatedBy],
    [CreatedOn],
    [ModifiedBy],
    [ModifiedOn]
)
SELECT
    F.[SiteCode],
    F.[ComplaintID],
    F.[CustCode],
    F.[ReceivedDate],
    F.[itemcode],
    F.[Quantity],
    F.[QtyWasted],
    F.[DefectCode],
    F.[RespondTo],
    F.[CustRefNumber],
    F.[IssueCredit],
    F.[CreditValue],
    F.[CreditAuthorizedBy],
    F.[CreditAuthorizationDate],
    F.[FinalResponse],
    F.[FinalResponseBy],
    F.[FinalResponseDate],
    F.[ComplaintStatus],
    F.[CriticalLevel],
    F.[Validity],
    F.[PkgTypeCode],
    F.[PkgNumFrom],
    F.[PkgNumTo],
    F.[RespondEmail],
    F.[RespondPhone],
    F.[CustItemCode],
    F.[ResponseDueDate],
    F.[CreatedBy],
    F.[CreatedOn],
    F.[ModifiedBy],
    F.[ModifiedOn]
FROM Filtered F
WHERE F.rn_pk = 1
  AND NOT EXISTS
  (
      SELECT 1
      FROM dbo.CustComplaint8DHdr T
      WHERE T.SiteCode = F.SiteCode
        AND T.ComplaintID = F.ComplaintID
  );

SET IDENTITY_INSERT dbo.CustComplaint8DHdr OFF;
GO

/* =====================================================================================================================
   3. CustComplaint8DTabActions
===================================================================================================================== */
INSERT INTO [dbo].[CustComplaint8DTabActions]
(
      [SiteCode]
    , [ComplaintID]
    , [ActionCode]
    , [ItemNo]
    , [Who]
    , [WhatActions]
    , [ActionStatus]
    , [WhenDt]
    , [VerificationBy]
    , [VerificationDt]
    , [ActiveStatusID]
    , [CreatedBy]
    , [CreatedOn]
    , [ModifiedBy]
    , [ModifiedOn]
)
SELECT
      SL.[SiteCode]
    , S.[ComplaintID]
    , S.[ActionCode]
    , S.[ItemNo]
    , S.[Who]
    , S.[WhatActions]
    , S.[ActionStatus]
    , S.[WhenDt]
    , S.[VerificationBy]
    , S.[VerificationDt]
    , S.[ActiveStatusID]
    , S.[CreatedBy]
    , S.[CreatedOn]
    , S.[ModifiedBy]
    , S.[ModifiedOn]
FROM [MESSUR].[dbo].[CustComplaint8DTabActions] S
CROSS JOIN
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
) SL
WHERE EXISTS
(
    SELECT 1
    FROM dbo.CustComplaint8DHdr H
    WHERE H.SiteCode = SL.SiteCode
      AND H.ComplaintID = S.ComplaintID
);
GO

/* =====================================================================================================================
   4. ItemFlexitagValueMast
===================================================================================================================== */
;WITH SiteList AS
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
),
Src AS
(
    SELECT
        SL.[SiteCode],
        S.[itemcode] AS LegacyItemCode,
        ISNULL(ICM.[SAP_code_new], S.[itemcode]) AS [itemcode],
        S.[FlexitagID],
        S.[TagValue],
        S.[CreatedBy],
        S.[CreatedOn],
        S.[ModifiedOn],
        S.[ModifiedBy],
        ROW_NUMBER() OVER
        (
            PARTITION BY
                SL.[SiteCode],
                ISNULL(ICM.[SAP_code_new], S.[itemcode]),
                S.[FlexitagID]
            ORDER BY S.[ModifiedOn] DESC, S.[CreatedOn] DESC
        ) AS rn
    FROM MESSUR.dbo.ItemFlexitagValueMast S
    CROSS JOIN SiteList SL
    LEFT JOIN config.ItemCodeMapping ICM
        ON S.itemcode = ICM.FS_code_old
)
INSERT INTO dbo.ItemFlexitagValueMast
(
    [SiteCode],
    [itemcode],
    [FlexitagID],
    [TagValue],
    [CreatedBy],
    [CreatedOn],
    [ModifiedOn],
    [ModifiedBy]
)
SELECT
    S.[SiteCode],
    S.[itemcode],
    S.[FlexitagID],
    S.[TagValue],
    S.[CreatedBy],
    S.[CreatedOn],
    S.[ModifiedOn],
    S.[ModifiedBy]
FROM Src S
WHERE S.rn = 1
  AND EXISTS
  (
      SELECT 1
      FROM dbo.ItemMast I
      WHERE I.SiteCode = S.SiteCode
        AND I.itemcode = S.itemcode
  )
  AND EXISTS
  (
      SELECT 1
      FROM dbo.ProdWIPMast P
      WHERE P.SiteCode = S.SiteCode
        AND P.itemcode = S.itemcode
  )
  AND NOT EXISTS
  (
      SELECT 1
      FROM dbo.ItemFlexitagValueMast T
      WHERE T.SiteCode   = S.SiteCode
        AND T.itemcode   = S.itemcode
        AND T.FlexitagID = S.FlexitagID
  );
GO

/* =====================================================================================================================
   5. ItemPkgNotesMast
===================================================================================================================== */
;WITH SiteList AS
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
),
Src AS
(
    SELECT
        SL.[SiteCode],
        ICM.[SAP_code_new]            AS [itemcode],
        CM.[SAP_Customer_Number]      AS [CustCode],
        S.[NoteLineNum],
        S.[NoteTypeCode],
        S.[Note],
        S.[PkgTypeCode],
        S.[CreatedBy],
        S.[CreatedOn],
        S.[ActiveStatusID],
        S.[ModifiedOn],
        S.[ModifiedBy],
        ROW_NUMBER() OVER
        (
            PARTITION BY
                SL.[SiteCode],
                ICM.[SAP_code_new],
                CM.[SAP_Customer_Number],
                S.[NoteLineNum],
                S.[NoteTypeCode]
            ORDER BY S.[PkgNotesID]
        ) AS rn
    FROM MESSUR.dbo.ItemPkgNotesMast S
    CROSS JOIN SiteList SL
    INNER JOIN config.ItemCodeMapping ICM
        ON S.[itemcode] = ICM.[FS_code_old]
    INNER JOIN config.SapCustomerMapping CM
        ON S.[CustCode] = CM.[Legacy_Customer_Number]
    INNER JOIN dbo.PkgTypeMast PT
        ON PT.[SiteCode] = SL.[SiteCode]
       AND PT.[PkgTypeCode] = S.[PkgTypeCode]
    WHERE S.[PkgTypeCode] IN (1,3)
)
INSERT INTO dbo.ItemPkgNotesMast
(
    [SiteCode],
    [itemcode],
    [CustCode],
    [NoteLineNum],
    [NoteTypeCode],
    [Note],
    [PkgTypeCode],
    [CreatedBy],
    [CreatedOn],
    [ActiveStatusID],
    [ModifiedOn],
    [ModifiedBy]
)
SELECT
    S.[SiteCode],
    S.[itemcode],
    S.[CustCode],
    S.[NoteLineNum],
    S.[NoteTypeCode],
    S.[Note],
    S.[PkgTypeCode],
    S.[CreatedBy],
    S.[CreatedOn],
    S.[ActiveStatusID],
    S.[ModifiedOn],
    S.[ModifiedBy]
FROM Src S
WHERE S.rn = 1
  AND NOT EXISTS
(
    SELECT 1
    FROM dbo.ItemPkgNotesMast T
    WHERE T.[SiteCode] = S.[SiteCode]
      AND T.[itemcode] = S.[itemcode]
      AND ISNULL(T.[CustCode], '') = ISNULL(S.[CustCode], '')
      AND T.[NoteLineNum] = S.[NoteLineNum]
      AND T.[NoteTypeCode] = S.[NoteTypeCode]
);
GO

/* =====================================================================================================================
   6. ItemTestMast
===================================================================================================================== */
;WITH SiteList AS
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
),
Src AS
(
    SELECT
        SL.[SiteCode],
        ISNULL(ICM.[SAP_code_new], S.[itemcode]) AS [itemcode],
        S.[TestCode],
        S.[UOMCode],
        S.[ProcessCode],
        S.[FormulaCode],
        S.[LabTestType],
        S.[DisplayOnChart],
        S.[TestEveryXXXSample],
        S.[TrendNum],
        S.[ChartType],
        S.[CertifyTest],
        S.[TargetBandHilight],
        S.[AgedToTargetFactor],
        S.[ItemChangeVerificationPercent],
        S.[TestProcedureDoc],
        S.[LastSpecID],
        S.[LastDateMaintained],
        S.[CreatedBy],
        S.[CreatedOn],
        S.[ActiveStatusID],
        S.[ModifiedOn],
        S.[ShortFormat],
        S.[ModifiedBy],
        S.[TestDisplayOrder],
        S.[TestAtFloor],
        S.[TestComments],
        ROW_NUMBER() OVER
        (
            PARTITION BY
                SL.[SiteCode],
                ISNULL(ICM.[SAP_code_new], S.[itemcode]),
                S.[TestCode]
            ORDER BY S.[itemcode], S.[TestCode]
        ) AS rn
    FROM MESSUR.dbo.ItemTestMast S
    CROSS JOIN SiteList SL
    LEFT JOIN config.ItemCodeMapping ICM
        ON S.itemcode = ICM.FS_code_old
)
INSERT INTO dbo.ItemTestMast
(
    [SiteCode],
    [itemcode],
    [TestCode],
    [UOMCode],
    [ProcessCode],
    [FormulaCode],
    [LabTestType],
    [DisplayOnChart],
    [TestEveryXXXSample],
    [TrendNum],
    [ChartType],
    [CertifyTest],
    [TargetBandHilight],
    [AgedToTargetFactor],
    [ItemChangeVerificationPercent],
    [TestProcedureDoc],
    [LastSpecID],
    [LastDateMaintained],
    [CreatedBy],
    [CreatedOn],
    [ActiveStatusID],
    [ModifiedOn],
    [ShortFormat],
    [ModifiedBy],
    [TestDisplayOrder],
    [TestAtFloor],
    [TestComments]
)
SELECT
    S.[SiteCode],
    S.[itemcode],
    S.[TestCode],
    S.[UOMCode],
    S.[ProcessCode],
    S.[FormulaCode],
    S.[LabTestType],
    S.[DisplayOnChart],
    S.[TestEveryXXXSample],
    S.[TrendNum],
    S.[ChartType],
    S.[CertifyTest],
    S.[TargetBandHilight],
    S.[AgedToTargetFactor],
    S.[ItemChangeVerificationPercent],
    S.[TestProcedureDoc],
    S.[LastSpecID],
    S.[LastDateMaintained],
    S.[CreatedBy],
    S.[CreatedOn],
    S.[ActiveStatusID],
    S.[ModifiedOn],
    S.[ShortFormat],
    S.[ModifiedBy],
    S.[TestDisplayOrder],
    S.[TestAtFloor],
    S.[TestComments]
FROM Src S
WHERE S.rn = 1
  AND EXISTS
  (
      SELECT 1
      FROM dbo.ProdWIPMast P
      WHERE P.SiteCode = S.SiteCode
        AND P.itemcode = S.itemcode
  )
  AND EXISTS
  (
      SELECT 1
      FROM dbo.TestMast TST
      WHERE TST.SiteCode = S.SiteCode
        AND TST.TestCode = S.TestCode
  )
  AND EXISTS
  (
      SELECT 1
      FROM dbo.UOMMast U
      WHERE U.UOMCode = S.UOMCode
  )
  AND
  (
      S.TrendNum IS NULL
      OR EXISTS
      (
          SELECT 1
          FROM dbo.TrendNumMast TN
          WHERE TN.TrendNum = S.TrendNum
      )
  )
  AND
  (
      S.TestProcedureDoc IS NULL
      OR EXISTS
      (
          SELECT 1
          FROM dbo.DocObjMast D
          WHERE D.SiteCode = S.SiteCode
            AND D.DocObjID = S.TestProcedureDoc
      )
  )
  AND
  (
      S.FormulaCode IS NULL
      OR EXISTS
      (
          SELECT 1
          FROM dbo.FormulaMast F
          WHERE F.SiteCode = S.SiteCode
            AND F.ProcessCode = S.ProcessCode
            AND F.FormulaCode = S.FormulaCode
      )
  )
  AND NOT EXISTS
  (
      SELECT 1
      FROM dbo.ItemTestMast T
      WHERE T.SiteCode = S.SiteCode
        AND T.itemcode = S.itemcode
        AND T.TestCode = S.TestCode
  );
GO
/* =====================================================================================================================
   7. MachineOutputPkgOperatingParams
===================================================================================================================== */
;WITH SiteList AS
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
),
Src AS
(
    SELECT
        SL.[SiteCode],
        ISNULL(ICM.[SAP_code_new], S.[itemcode]) AS [itemcode],
        ISNULL(MM.[New_MachineCode], S.[MachineCode]) AS [MachineCode],
        S.[PkgTypeCode],
        S.[PkgCountPerHour],
        S.[PkgCountPerHourOverride],
        S.[SampleEveryXXXPkg],
        S.[ModifiedOn],
        S.[PkgNumberingId],
        S.[QASamplingFrequency],
        S.[SampleDelay],
        S.[UnitsIn],
        S.[UnitsPerHour],
        S.[CreatedBy],
        S.[ModifiedBy],
        ROW_NUMBER() OVER
        (
            PARTITION BY
                SL.[SiteCode],
                ISNULL(ICM.[SAP_code_new], S.[itemcode]),
                ISNULL(MM.[New_MachineCode], S.[MachineCode])
            ORDER BY S.[itemcode], S.[MachineCode], S.[PkgTypeCode]
        ) AS rn
    FROM MESSUR.dbo.MachineOutputPkgOperatingParams S
    CROSS JOIN SiteList SL
    LEFT JOIN config.ItemCodeMapping ICM
        ON S.itemcode = ICM.FS_code_old
    LEFT JOIN config.MachineCodeMapping MM
        ON S.MachineCode = MM.Current_MachineCode
)
INSERT INTO dbo.MachineOutputPkgOperatingParams
(
    [SiteCode],
    [itemcode],
    [MachineCode],
    [PkgTypeCode],
    [PkgCountPerHour],
    [PkgCountPerHourOverride],
    [SampleEveryXXXPkg],
    [ModifiedOn],
    [PkgNumberingId],
    [QASamplingFrequency],
    [SampleDelay],
    [UnitsIn],
    [UnitsPerHour],
    [CreatedBy],
    [ModifiedBy]
)
SELECT
    S.[SiteCode],
    S.[itemcode],
    S.[MachineCode],
    S.[PkgTypeCode],
    S.[PkgCountPerHour],
    S.[PkgCountPerHourOverride],
    S.[SampleEveryXXXPkg],
    S.[ModifiedOn],
    S.[PkgNumberingId],
    S.[QASamplingFrequency],
    S.[SampleDelay],
    S.[UnitsIn],
    S.[UnitsPerHour],
    S.[CreatedBy],
    S.[ModifiedBy]
FROM Src S
WHERE S.rn = 1
AND EXISTS
(
    SELECT 1
    FROM dbo.ItemPkgHierarchy P
    WHERE P.SiteCode = S.SiteCode
      AND P.itemcode = S.itemcode
      AND P.PkgTypeCode = S.PkgTypeCode
)
AND EXISTS
(
    SELECT 1
    FROM dbo.MachineOutputItemOperatingParams M
    WHERE M.SiteCode = S.SiteCode
      AND M.itemcode = S.itemcode
      AND M.MachineCode = S.MachineCode
)
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.MachineOutputPkgOperatingParams T
    WHERE T.SiteCode    = S.SiteCode
      AND T.itemcode    = S.itemcode
      AND T.MachineCode = S.MachineCode
);
GO
/* =====================================================================================================================
   8. MachineProcessDtl
===================================================================================================================== */
;WITH SiteList AS
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
),
Src AS
(
    SELECT
        SL.[SiteCode],
        ISNULL(MM.[New_MachineCode], S.[MachineCode]) AS [MachineCode],
        S.[ProcessCode],
        S.[CreatedBy],
        S.[CreatedOn],
        S.[ModifiedOn],
        ROW_NUMBER() OVER
        (
            PARTITION BY
                SL.[SiteCode],
                ISNULL(MM.[New_MachineCode], S.[MachineCode]),
                S.[ProcessCode]
            ORDER BY S.[MachineCode], S.[ProcessCode]
        ) AS rn
    FROM MESSUR.dbo.MachineProcessDtl S
    CROSS JOIN SiteList SL
    LEFT JOIN config.MachineCodeMapping MM
        ON S.MachineCode = MM.Current_MachineCode
)
INSERT INTO dbo.MachineProcessDtl
(
    [SiteCode],
    [MachineCode],
    [ProcessCode],
    [CreatedBy],
    [CreatedOn],
    [ModifiedOn]
)
SELECT
    S.[SiteCode],
    S.[MachineCode],
    S.[ProcessCode],
    S.[CreatedBy],
    S.[CreatedOn],
    S.[ModifiedOn]
FROM Src S
WHERE S.rn = 1
AND EXISTS
(
    SELECT 1
    FROM dbo.MachineMast M
    WHERE M.SiteCode = S.SiteCode
      AND M.MachineCode = S.MachineCode
)
AND EXISTS
(
    SELECT 1
    FROM dbo.ProcessMast P
    WHERE P.ProcessCode = S.ProcessCode
)
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.MachineProcessDtl T
    WHERE T.SiteCode    = S.SiteCode
      AND T.MachineCode = S.MachineCode
      AND T.ProcessCode = S.ProcessCode
);
GO

/* =====================================================================================================================
   9. MachineSkills
===================================================================================================================== */
;WITH SiteList AS
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
),
Src AS
(
    SELECT
        SL.[SiteCode],
        ISNULL(MM.[New_MachineCode], S.[MachineCode]) AS [MachineCode],
        CASE 
            WHEN S.[SkillCode] = 'Opr' THEN 'Ope'
            ELSE S.[SkillCode]
        END AS [SkillCode],
        S.[CreatedBy],
        S.[CreatedOn],
        S.[ModifiedOn],
        ROW_NUMBER() OVER
        (
            PARTITION BY
                SL.[SiteCode],
                ISNULL(MM.[New_MachineCode], S.[MachineCode]),
                CASE 
                    WHEN S.[SkillCode] = 'Opr' THEN 'Ope'
                    ELSE S.[SkillCode]
                END
            ORDER BY S.[MachineCode], S.[SkillCode]
        ) AS rn
    FROM MESSUR.dbo.MachineSkills S
    CROSS JOIN SiteList SL
    LEFT JOIN config.MachineCodeMapping MM
        ON S.[MachineCode] = MM.[Current_MachineCode]
)
INSERT INTO dbo.MachineSkills
(
    [SiteCode],
    [MachineCode],
    [SkillCode],
    [CreatedBy],
    [CreatedOn],
    [ModifiedOn]
)
SELECT
    S.[SiteCode],
    S.[MachineCode],
    S.[SkillCode],
    S.[CreatedBy],
    S.[CreatedOn],
    S.[ModifiedOn]
FROM Src S
WHERE S.rn = 1
AND EXISTS
(
    SELECT 1
    FROM dbo.MachineMast M
    WHERE M.[SiteCode] = S.[SiteCode]
      AND M.[MachineCode] = S.[MachineCode]
)
AND EXISTS
(
    SELECT 1
    FROM dbo.SkillMast K
    WHERE K.[SkillCode] = S.[SkillCode]
)
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.MachineSkills T
    WHERE T.[SiteCode] = S.[SiteCode]
      AND T.[MachineCode] = S.[MachineCode]
      AND T.[SkillCode] = S.[SkillCode]
);
GO


/* =====================================================================================================================
   10. CustComplaint8DDtl
===================================================================================================================== */
INSERT INTO [dbo].[CustComplaint8DDtl]
(
      [SiteCode]
    , [ComplaintID]
    , [ActionCode]
    , [Actions1]
    , [Actions2]
    , [Actions3]
    , [Actions4]
    , [Actions5]
    , [Actions6]
    , [ActionBy]
    , [ActionDate]
    , [ActionCompleteDate]
    , [CreatedBy]
    , [CreatedOn]
    , [ModifiedBy]
    , [ModifiedOn]
)
SELECT
      SL.[SiteCode]
    , S.[ComplaintID]
    , S.[ActionCode]
    , S.[Actions1]
    , S.[Actions2]
    , S.[Actions3]
    , S.[Actions4]
    , S.[Actions5]
    , S.[Actions6]
    , S.[ActionBy]
    , S.[ActionDate]
    , S.[ActionCompleteDate]
    , S.[CreatedBy]
    , S.[CreatedOn]
    , S.[ModifiedBy]
    , S.[ModifiedOn]
FROM [MESSUR].[dbo].[CustComplaint8DDtl] S
CROSS JOIN
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
) SL
WHERE
(
    S.[ActionBy] IS NULL
    OR EXISTS
    (
        SELECT 1
        FROM [MESSUR].[dbo].[EmployeeMast] E
        LEFT JOIN
        (
            SELECT EmployeeID, MAX(ModifiedOn) AS LastLogin
            FROM [MESSUR].[dbo].[EventDtlLogOn]
            WHERE ModifiedOn > DATEADD(DAY, -180, GETDATE())
            GROUP BY EmployeeID
        ) L
            ON E.EmployeeID = L.EmployeeID
        WHERE E.EmployeeID = S.ActionBy
          AND E.ActiveStatusID = 1
          AND L.LastLogin IS NOT NULL
    )
)
AND EXISTS
(
    SELECT 1
    FROM dbo.CustComplaint8DHdr H
    WHERE H.SiteCode = SL.SiteCode
      AND H.ComplaintID = S.ComplaintID
)
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.CustComplaint8DDtl T
    WHERE T.SiteCode = SL.SiteCode
      AND T.ComplaintID = S.ComplaintID
      AND T.ActionCode = S.ActionCode
);
GO


/* =====================================================================================================================
   11. CustComplaintDocuments
===================================================================================================================== */
INSERT INTO [dbo].[CustComplaintDocuments]
(
      [SiteCode]
    , [ComplaintID]
    , [Filenames]
    , [ACtiveStatusID]
    , [CreatedBy]
    , [CreatedOn]
    , [ModifiedBy]
    , [ModifiedOn]
)
SELECT
      SL.[SiteCode]
    , S.[ComplaintID]
    , S.[Filenames]
    , S.[ACtiveStatusID]
    , S.[CreatedBy]
    , S.[CreatedOn]
    , S.[ModifiedBy]
    , S.[ModifiedOn]
FROM [MESSUR].[dbo].[CustComplaintDocuments] S
CROSS JOIN
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
) SL
WHERE EXISTS
(
    SELECT 1
    FROM dbo.CustComplaint8DHdr H
    WHERE H.SiteCode = SL.SiteCode
      AND H.ComplaintID = S.ComplaintID
)
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.CustComplaintDocuments T
    WHERE T.SiteCode = SL.SiteCode
      AND T.ComplaintID = S.ComplaintID
      AND T.Filenames = S.Filenames
);
GO

/* =====================================================================================================================
   12. ItemTestSpecDtl
===================================================================================================================== */
IF OBJECT_ID('tempdb..#ItemTestSpecDtl_ToLoad') IS NOT NULL
    DROP TABLE #ItemTestSpecDtl_ToLoad;

;WITH SiteList AS
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
),
BaseSrc AS
(
    SELECT
        SL.[SiteCode],
        ISNULL(ICM.[SAP_code_new], S.[itemcode]) AS [itemcode],
        RTRIM(S.[TestCode]) AS [TestCode],
        S.[ProtID],
        S.[SpecID],
        S.[UnitsToTest],
        S.[AvgTarget],
        S.[AvgUppRej],
        S.[AvgLowRej],
        S.[AvgUppCtrl],
        S.[AvgLowCtrl],
        S.[AvgMin],
        S.[AvgMax],
        S.[SDTarget],
        S.[SDUppRej],
        S.[SDUppCtrl],
        S.[OutPercent],
        S.[TargetAdjusted],
        S.[IsTestRequired],
        CASE WHEN UC.[UserID] IS NOT NULL THEN S.[CreatedBy] ELSE 1 END AS [CreatedBy],
        S.[CreatedOn],
        S.[AllowRecordEdit],
        S.[ModifiedOn],
        CASE WHEN UM.[UserID] IS NOT NULL THEN S.[ModifiedBy] ELSE 1 END AS [ModifiedBy],
        S.[PpKRejectLimit],
        S.[ReasonToChange]
    FROM MESSUR.dbo.ItemTestSpecDtl S
    CROSS JOIN SiteList SL
    LEFT JOIN config.ItemCodeMapping ICM
        ON S.[itemcode] = ICM.[FS_code_old]
    LEFT JOIN dbo.UserMast UC
        ON UC.[UserID] = S.[CreatedBy]
    LEFT JOIN dbo.UserMast UM
        ON UM.[UserID] = S.[ModifiedBy]
),
Deduped AS
(
    SELECT
        B.*,
        ROW_NUMBER() OVER
        (
            PARTITION BY
                B.[SiteCode],
                B.[itemcode],
                B.[TestCode],
                B.[ProtID],
                B.[SpecID]
            ORDER BY
                B.[ModifiedOn] DESC,
                B.[CreatedOn] DESC
        ) AS rn
    FROM BaseSrc B
    WHERE EXISTS
    (
        SELECT 1
        FROM dbo.ItemTestMast IT
        WHERE IT.SiteCode = B.SiteCode
          AND IT.itemcode = B.itemcode
          AND RTRIM(IT.TestCode) = B.TestCode
    )
)
SELECT
    [SiteCode],
    [itemcode],
    [TestCode],
    [ProtID],
    [SpecID],
    [UnitsToTest],
    [AvgTarget],
    [AvgUppRej],
    [AvgLowRej],
    [AvgUppCtrl],
    [AvgLowCtrl],
    [AvgMin],
    [AvgMax],
    [SDTarget],
    [SDUppRej],
    [SDUppCtrl],
    [OutPercent],
    [TargetAdjusted],
    [IsTestRequired],
    [CreatedBy],
    [CreatedOn],
    [AllowRecordEdit],
    [ModifiedOn],
    [ModifiedBy],
    [PpKRejectLimit],
    [ReasonToChange]
INTO #ItemTestSpecDtl_ToLoad
FROM Deduped
WHERE rn = 1;

DISABLE TRIGGER trgInsItemTestSpecDtl ON dbo.ItemTestSpecDtl;

INSERT INTO dbo.ItemTestSpecDtl
(
    [SiteCode],
    [itemcode],
    [TestCode],
    [ProtID],
    [SpecID],
    [UnitsToTest],
    [AvgTarget],
    [AvgUppRej],
    [AvgLowRej],
    [AvgUppCtrl],
    [AvgLowCtrl],
    [AvgMin],
    [AvgMax],
    [SDTarget],
    [SDUppRej],
    [SDUppCtrl],
    [OutPercent],
    [TargetAdjusted],
    [IsTestRequired],
    [CreatedBy],
    [CreatedOn],
    [AllowRecordEdit],
    [ModifiedOn],
    [ModifiedBy],
    [PpKRejectLimit],
    [ReasonToChange]
)
SELECT
    S.[SiteCode],
    S.[itemcode],
    S.[TestCode],
    S.[ProtID],
    S.[SpecID],
    S.[UnitsToTest],
    S.[AvgTarget],
    S.[AvgUppRej],
    S.[AvgLowRej],
    S.[AvgUppCtrl],
    S.[AvgLowCtrl],
    S.[AvgMin],
    S.[AvgMax],
    S.[SDTarget],
    S.[SDUppRej],
    S.[SDUppCtrl],
    S.[OutPercent],
    S.[TargetAdjusted],
    S.[IsTestRequired],
    S.[CreatedBy],
    S.[CreatedOn],
    S.[AllowRecordEdit],
    S.[ModifiedOn],
    S.[ModifiedBy],
    S.[PpKRejectLimit],
    S.[ReasonToChange]
FROM #ItemTestSpecDtl_ToLoad S
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.ItemTestSpecDtl T
    WHERE T.SiteCode = S.SiteCode
      AND T.itemcode = S.itemcode
      AND RTRIM(T.TestCode) = S.TestCode
      AND T.ProtID = S.ProtID
      AND T.SpecID = S.SpecID
);

ENABLE TRIGGER trgInsItemTestSpecDtl ON dbo.ItemTestSpecDtl;

DROP TABLE #ItemTestSpecDtl_ToLoad;
GO
/* =====================================================================================================================
   13. MachineOutputItemOperatingParams
===================================================================================================================== */
;WITH SiteList AS
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
),
Src AS
(
    SELECT
        SL.[SiteCode],
        ISNULL(ICM.[SAP_code_new], S.[itemcode]) AS [itemcode],
        ISNULL(MM.[New_MachineCode], S.[MachineCode]) AS [MachineCode],
        S.[ProcessCode],
        S.[PrimaryAlternate],
        S.[SetupTimeMinutes],
        S.[SetupDocument],
        S.[Speed],
        S.[Efficiency],
        S.[WastagePercent],
        S.[LabelPrintSwitch],
        S.[CreatedBy],
        S.[CreatedOn],
        S.[LastDateMaintained],
        S.[ModifiedOn],
        S.[SampleEveryXXXMinutes],
        S.[ModifiedBy],
        S.[ClosedWith],
        ROW_NUMBER() OVER
        (
            PARTITION BY
                SL.[SiteCode],
                ISNULL(ICM.[SAP_code_new], S.[itemcode]),
                ISNULL(MM.[New_MachineCode], S.[MachineCode])
            ORDER BY
                S.[itemcode],
                S.[MachineCode],
                S.[ProcessCode],
                S.[PrimaryAlternate]
        ) AS rn
    FROM MESSUR.dbo.MachineOutputItemOperatingParams S
    CROSS JOIN SiteList SL
    LEFT JOIN config.ItemCodeMapping ICM
        ON S.itemcode = ICM.FS_code_old
    LEFT JOIN config.MachineCodeMapping MM
        ON S.MachineCode = MM.Current_MachineCode
)
INSERT INTO dbo.MachineOutputItemOperatingParams
(
    [SiteCode],
    [itemcode],
    [MachineCode],
    [ProcessCode],
    [PrimaryAlternate],
    [SetupTimeMinutes],
    [SetupDocument],
    [Speed],
    [Efficiency],
    [WastagePercent],
    [LabelPrintSwitch],
    [CreatedBy],
    [CreatedOn],
    [LastDateMaintained],
    [ModifiedOn],
    [SampleEveryXXXMinutes],
    [ModifiedBy],
    [ClosedWith]
)
SELECT
    S.[SiteCode],
    S.[itemcode],
    S.[MachineCode],
    S.[ProcessCode],
    S.[PrimaryAlternate],
    S.[SetupTimeMinutes],
    S.[SetupDocument],
    S.[Speed],
    S.[Efficiency],
    S.[WastagePercent],
    S.[LabelPrintSwitch],
    S.[CreatedBy],
    S.[CreatedOn],
    S.[LastDateMaintained],
    S.[ModifiedOn],
    S.[SampleEveryXXXMinutes],
    S.[ModifiedBy],
    S.[ClosedWith]
FROM Src S
WHERE S.rn = 1
AND EXISTS
(
    SELECT 1
    FROM dbo.MachineProcessDtl MP
    WHERE MP.SiteCode = S.SiteCode
      AND MP.MachineCode = S.MachineCode
      AND MP.ProcessCode = S.ProcessCode
)
AND EXISTS
(
    SELECT 1
    FROM dbo.ProdWIPMast PW
    WHERE PW.SiteCode = S.SiteCode
      AND PW.itemcode = S.itemcode
      AND PW.ProcessCode = S.ProcessCode
)
AND
(
    S.LabelPrintSwitch IS NULL
    OR EXISTS
    (
        SELECT 1
        FROM dbo.ItemPkgHierarchy P
        WHERE P.SiteCode = S.SiteCode
          AND P.itemcode = S.itemcode
          AND P.PkgTypeCode = S.LabelPrintSwitch
    )
)
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.MachineOutputItemOperatingParams T
    WHERE T.SiteCode    = S.SiteCode
      AND T.itemcode    = S.itemcode
      AND T.MachineCode = S.MachineCode
);
GO
/* =====================================================================================================================
   14. CustComplaint8DTeamMembersMast
===================================================================================================================== */
SET IDENTITY_INSERT [dbo].[CustComplaint8DTeamMembersMast] ON;

INSERT INTO [dbo].[CustComplaint8DTeamMembersMast]
(
      [SiteCode]
    , [MemberID]
    , [MemberName]
    , [MemberPhone]
    , [MemberEmail]
    , [MemberDepartment]
    , [ActiveStatusID]
    , [CreatedBy]
    , [CreatedOn]
    , [ModifiedBy]
    , [ModifiedOn]
)
SELECT
      SL.[SiteCode]
    , S.[MemberID]
    , S.[MemberName]
    , S.[MemberPhone]
    , S.[MemberEmail]
    , S.[MemberDepartment]
    , S.[ActiveStatusID]
    , S.[CreatedBy]
    , S.[CreatedOn]
    , S.[ModifiedBy]
    , S.[ModifiedOn]
FROM [MESSUR].[dbo].[CustComplaint8DTeamMembersMast] S
CROSS JOIN
(
    SELECT 'ID' AS [SiteCode]
    UNION ALL
    SELECT 'IC' AS [SiteCode]
) SL
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.CustComplaint8DTeamMembersMast T
    WHERE T.SiteCode = SL.SiteCode
      AND T.MemberID = S.MemberID
);

SET IDENTITY_INSERT [dbo].[CustComplaint8DTeamMembersMast] OFF;
GO
