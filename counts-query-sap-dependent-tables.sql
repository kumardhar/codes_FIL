USE [MESGLOBAL_2026_test];
GO

SELECT 
    TableName,
    ISNULL([ID], 0) AS ID_Count,
    ISNULL([IC], 0) AS IC_Count
FROM
(
    SELECT 'CertFormatMast' AS TableName, SiteCode FROM dbo.CertFormatMast WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'CustComplaint8DHdr', SiteCode FROM dbo.CustComplaint8DHdr WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'CustComplaint8DTabActions', SiteCode FROM dbo.CustComplaint8DTabActions WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'ItemFlexitagValueMast', SiteCode FROM dbo.ItemFlexitagValueMast WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'ItemPkgNotesMast', SiteCode FROM dbo.ItemPkgNotesMast WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'ItemTestSpecDtl', SiteCode FROM dbo.ItemTestSpecDtl WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'ItemTestMast', SiteCode FROM dbo.ItemTestMast WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'MachineOutputPkgOperatingParams', SiteCode FROM dbo.MachineOutputPkgOperatingParams WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'MachineOutputItemOperatingParams', SiteCode FROM dbo.MachineOutputItemOperatingParams WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'MachineProcessDtl', SiteCode FROM dbo.MachineProcessDtl WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'MachineSkills', SiteCode FROM dbo.MachineSkills WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'CustComplaint8DDtl', SiteCode FROM dbo.CustComplaint8DDtl WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'CustComplaintDocuments', SiteCode FROM dbo.CustComplaintDocuments WHERE SiteCode IN ('ID','IC')
    UNION ALL SELECT 'CustComplaint8DTeamMembersMast', SiteCode FROM dbo.CustComplaint8DTeamMembersMast WHERE SiteCode IN ('ID','IC')
) AS Src
PIVOT
(
    COUNT(SiteCode)
    FOR SiteCode IN ([ID], [IC])
) AS Pvt
ORDER BY TableName;