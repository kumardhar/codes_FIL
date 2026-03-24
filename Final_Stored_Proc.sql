CREATE TABLE dbo.DQ_TemplateMaster (
    TemplateID      INT IDENTITY PRIMARY KEY,
    TemplateName    VARCHAR(200),
    IsActive        BIT DEFAULT 1
);


CREATE TABLE dbo.DQ_SheetMaster (
    SheetID         INT IDENTITY PRIMARY KEY,
    TemplateID      INT FOREIGN KEY REFERENCES dbo.DQ_TemplateMaster(TemplateID),
    SheetName       VARCHAR(200),
    TargetDB        VARCHAR(200),     -- e.g., 'StagingDB'
    TargetSchema    VARCHAR(200),     -- e.g., 'stg'
    TargetTable     VARCHAR(200),     -- e.g., 'Customer'
    IsActive        BIT DEFAULT 1
);

CREATE TABLE dbo.DQ_ColumnRules (
    RuleID              INT IDENTITY PRIMARY KEY,
    TemplateID          INT,
    SheetID             INT,
    ColumnName          VARCHAR(200),

    -- Validation flags
    Check_NotNull       BIT DEFAULT 0,
    Check_DataType      BIT DEFAULT 0,
    Check_MaxLength     BIT DEFAULT 0,
    Check_DomainValue   BIT DEFAULT 0,
    Check_FK            BIT DEFAULT 0,
    Check_BusinessRule  BIT DEFAULT 0,
    IsNaturalKey        BIT DEFAULT 0,

    -- Reference info
    ExpectedDataType    VARCHAR(50),
    MaxLength           INT,
    DomainList          VARCHAR(MAX),      -- comma-separated allowed values
    FK_DB               VARCHAR(200),
    FK_Schema           VARCHAR(200),
    FK_Table            VARCHAR(200),
    FK_Column           VARCHAR(200),

    BusinessRuleSQL     VARCHAR(MAX),      -- dynamic custom rule
    IsActive            BIT DEFAULT 1
);


CREATE TABLE dbo.DQ_ErrorLog (
    ErrorLogID      BIGINT IDENTITY PRIMARY KEY,
    TemplateID      INT,
    SheetID         INT,
    TemplateName    VARCHAR(200),
    SheetName       VARCHAR(200),
    TargetTable     VARCHAR(200),
    NaturalKeyValue VARCHAR(500),
    ColumnName      VARCHAR(200),
	ColumnValue      VARCHAR(200),
    ErrorCode       VARCHAR(50),
    ErrorMessage    VARCHAR(500),
    ErrorRecord     VARCHAR(MAX),
    LogDT           DATETIME DEFAULT GETDATE()
);

-----------------------------------------------------------------------------------------------------------------------------

CREATE OR ALTER PROCEDURE dbo.Run_DataQualityChecks
AS
BEGIN
    SET NOCOUNT ON;

    --------------------------------------------------------------------
    -- Variables for column-level checks
    --------------------------------------------------------------------
    DECLARE 
        @TemplateID         INT,
        @SheetID            INT,
        @TemplateName       VARCHAR(200),
        @SheetName          VARCHAR(200),
        @TargetDB           VARCHAR(200),
        @TargetSchema       VARCHAR(200),
        @TargetTable        VARCHAR(200),
        @ColumnName         VARCHAR(200),

        @Check_NotNull      BIT,
        @Check_DataType     BIT,
        @Check_MaxLength    BIT,
        @Check_DomainValue  BIT,
        @Check_FK           BIT,
        @Check_BusinessRule BIT,
        @IsNaturalKey       BIT,
        @Check_Range        BIT,
        @Check_DateFmt      BIT,
        @Check_Email        BIT,

        @ExpectedDataType   VARCHAR(50),
        @MaxLength          INT,
        @DomainList         VARCHAR(MAX),
        @FK_DB              VARCHAR(200),
        @FK_Schema          VARCHAR(200),
        @FK_Table           VARCHAR(200),
        @FK_Column          VARCHAR(200),
        @BusinessRuleSQL    VARCHAR(MAX),
        @MinValue           VARCHAR(50),
        @MaxValue           VARCHAR(50),
        @DateFormat         VARCHAR(20),

        @FullTableName      NVARCHAR(500),
        @SQL                NVARCHAR(MAX);

    --------------------------------------------------------------------
    -- Cursor: iterate through rules (column-level checks)
    --------------------------------------------------------------------
    DECLARE rule_cursor CURSOR FOR
    SELECT 
        t.TemplateID, s.SheetID, t.TemplateName, s.SheetName,
        s.TargetDB, s.TargetSchema, s.TargetTable,
        r.ColumnName,
        r.Check_NotNull, r.Check_DataType, r.Check_MaxLength,
        r.Check_DomainValue, r.Check_FK, r.Check_BusinessRule,
        r.IsNaturalKey,
        ISNULL(r.Check_Range,0)   AS Check_Range,
        ISNULL(r.Check_DateFmt,0) AS Check_DateFmt,
        ISNULL(r.Check_Email,0)   AS Check_Email,
        r.ExpectedDataType, r.MaxLength, r.DomainList,
        r.FK_DB, r.FK_Schema, r.FK_Table, r.FK_Column,
        r.BusinessRuleSQL, r.MinValue, r.MaxValue, r.DateFormat
    FROM dbo.DQ_TemplateMaster t
    JOIN dbo.DQ_SheetMaster s
        ON t.TemplateID = s.TemplateID AND s.IsActive = 1
    JOIN dbo.DQ_ColumnRules r
        ON r.TemplateID = t.TemplateID AND r.SheetID = s.SheetID AND r.IsActive = 1
    WHERE t.IsActive = 1;

    OPEN rule_cursor;

    FETCH NEXT FROM rule_cursor INTO
        @TemplateID, @SheetID, @TemplateName, @SheetName,
        @TargetDB, @TargetSchema, @TargetTable,
        @ColumnName,
        @Check_NotNull, @Check_DataType, @Check_MaxLength,
        @Check_DomainValue, @Check_FK, @Check_BusinessRule,
        @IsNaturalKey,
        @Check_Range, @Check_DateFmt, @Check_Email,
        @ExpectedDataType, @MaxLength, @DomainList,
        @FK_DB, @FK_Schema, @FK_Table, @FK_Column,
        @BusinessRuleSQL, @MinValue, @MaxValue, @DateFormat;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @FullTableName =
            QUOTENAME(@TargetDB) + '.' +
            QUOTENAME(@TargetSchema) + '.' +
            QUOTENAME(@TargetTable);

        ----------------------------------------------------------------
        -- 1) NOT NULL CHECK
        ----------------------------------------------------------------
        IF @Check_NotNull = 1
        BEGIN
            SET @SQL = '
            INSERT INTO dbo.DQ_ErrorLog
            (TemplateID, SheetID, TemplateName, SheetName, TargetTable,
             NaturalKeyValue, ColumnName, ColumnValue,
             ErrorCode, ErrorMessage, ErrorRecord)
            SELECT
                ' + CAST(@TemplateID AS VARCHAR(20)) + ',
                ' + CAST(@SheetID AS VARCHAR(20)) + ',
                ''' + REPLACE(@TemplateName,'''','''''') + ''',
                ''' + REPLACE(@SheetName,'''','''''') + ''',
                ''' + REPLACE(@TargetTable,'''','''''') + ''',
                NULL,
                ''' + REPLACE(@ColumnName,'''','''''') + ''',
                NULL,
                ''ERR_NULL'',
                ''Mandatory value missing'',
                (SELECT t.* FOR JSON PATH)
            FROM ' + @FullTableName + ' t
            WHERE t.' + QUOTENAME(@ColumnName) + ' IS NULL;';
            EXEC (@SQL);
        END;

        ----------------------------------------------------------------
        -- 2) MAX LENGTH CHECK
        ----------------------------------------------------------------
        IF @Check_MaxLength = 1 AND @MaxLength IS NOT NULL
        BEGIN
            SET @SQL = '
            INSERT INTO dbo.DQ_ErrorLog
            (TemplateID, SheetID, TemplateName, SheetName, TargetTable,
             NaturalKeyValue, ColumnName, ColumnValue,
             ErrorCode, ErrorMessage, ErrorRecord)
            SELECT
                ' + CAST(@TemplateID AS VARCHAR(20)) + ',
                ' + CAST(@SheetID AS VARCHAR(20)) + ',
                ''' + REPLACE(@TemplateName,'''','''''') + ''',
                ''' + REPLACE(@SheetName,'''','''''') + ''',
                ''' + REPLACE(@TargetTable,'''','''''') + ''',
                NULL,
                ''' + REPLACE(@ColumnName,'''','''''') + ''',
                LEFT(CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(200)),200),
                ''ERR_LEN'',
                ''Exceeds maximum length'',
                (SELECT t.* FOR JSON PATH)
            FROM ' + @FullTableName + ' t
            WHERE t.' + QUOTENAME(@ColumnName) + ' IS NOT NULL
              AND LEN(CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(MAX))) > ' + CAST(@MaxLength AS VARCHAR(20)) + ';';
            EXEC (@SQL);
        END;

        ----------------------------------------------------------------
        -- 3) DATA TYPE CHECK (int/decimal/date)
        ----------------------------------------------------------------
        IF @Check_DataType = 1 AND @ExpectedDataType IS NOT NULL
        BEGIN
            DECLARE @TypePredicate NVARCHAR(MAX) = N'1=0';

            IF LOWER(@ExpectedDataType) LIKE 'int%'
                SET @TypePredicate = N'TRY_CONVERT(INT, t.' + QUOTENAME(@ColumnName) + N') IS NULL';
            ELSE IF LOWER(@ExpectedDataType) LIKE 'decimal%' OR LOWER(@ExpectedDataType) LIKE 'numeric%'
                SET @TypePredicate = N'TRY_CONVERT(DECIMAL(18,4), t.' + QUOTENAME(@ColumnName) + N') IS NULL';
            ELSE IF LOWER(@ExpectedDataType) LIKE 'date%'
                SET @TypePredicate = N'TRY_CONVERT(DATE, t.' + QUOTENAME(@ColumnName) + N') IS NULL';

            SET @SQL = '
            INSERT INTO dbo.DQ_ErrorLog
            (TemplateID, SheetID, TemplateName, SheetName, TargetTable,
             NaturalKeyValue, ColumnName, ColumnValue,
             ErrorCode, ErrorMessage, ErrorRecord)
            SELECT
                ' + CAST(@TemplateID AS VARCHAR(20)) + ',
                ' + CAST(@SheetID AS VARCHAR(20)) + ',
                ''' + REPLACE(@TemplateName,'''','''''') + ''',
                ''' + REPLACE(@SheetName,'''','''''') + ''',
                ''' + REPLACE(@TargetTable,'''','''''') + ''',
                NULL,
                ''' + REPLACE(@ColumnName,'''','''''') + ''',
                LEFT(CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(200)),200),
                ''ERR_DTYPE'',
                ''Invalid data type'',
                (SELECT t.* FOR JSON PATH)
            FROM ' + @FullTableName + ' t
            WHERE t.' + QUOTENAME(@ColumnName) + ' IS NOT NULL
              AND (' + @TypePredicate + ');';
            EXEC (@SQL);
        END;

        ----------------------------------------------------------------
        -- 4) DATE FORMAT CHECK (style-based)
        ----------------------------------------------------------------
        IF @Check_DateFmt = 1 AND @DateFormat IS NOT NULL
        BEGIN
            SET @SQL = '
            INSERT INTO dbo.DQ_ErrorLog
            (TemplateID, SheetID, TemplateName, SheetName, TargetTable,
             NaturalKeyValue, ColumnName, ColumnValue,
             ErrorCode, ErrorMessage, ErrorRecord)
            SELECT
                ' + CAST(@TemplateID AS VARCHAR(20)) + ',
                ' + CAST(@SheetID AS VARCHAR(20)) + ',
                ''' + REPLACE(@TemplateName,'''','''''') + ''',
                ''' + REPLACE(@SheetName,'''','''''') + ''',
                ''' + REPLACE(@TargetTable,'''','''''') + ''',
                NULL,
                ''' + REPLACE(@ColumnName,'''','''''') + ''',
                LEFT(CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(200)),200),
                ''ERR_DATEFMT'',
                ''Invalid date format'',
                (SELECT t.* FOR JSON PATH)
            FROM ' + @FullTableName + ' t
            WHERE t.' + QUOTENAME(@ColumnName) + ' IS NOT NULL
              AND TRY_CONVERT(DATE, t.' + QUOTENAME(@ColumnName) + ', ' + @DateFormat + ') IS NULL;';
            EXEC (@SQL);
        END;

        ----------------------------------------------------------------
        -- 5) RANGE CHECK (MinValue / MaxValue)
        ----------------------------------------------------------------
        IF @Check_Range = 1 AND (@MinValue IS NOT NULL OR @MaxValue IS NOT NULL)
        BEGIN
            SET @SQL = '
            INSERT INTO dbo.DQ_ErrorLog
            (TemplateID, SheetID, TemplateName, SheetName, TargetTable,
             NaturalKeyValue, ColumnName, ColumnValue,
             ErrorCode, ErrorMessage, ErrorRecord)
            SELECT
                ' + CAST(@TemplateID AS VARCHAR(20)) + ',
                ' + CAST(@SheetID AS VARCHAR(20)) + ',
                ''' + REPLACE(@TemplateName,'''','''''') + ''',
                ''' + REPLACE(@SheetName,'''','''''') + ''',
                ''' + REPLACE(@TargetTable,'''','''''') + ''',
                NULL,
                ''' + REPLACE(@ColumnName,'''','''''') + ''',
                LEFT(CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(200)),200),
                ''ERR_RANGE'',
                ''Value outside allowed range'',
                (SELECT t.* FOR JSON PATH)
            FROM ' + @FullTableName + ' t
            WHERE t.' + QUOTENAME(@ColumnName) + ' IS NOT NULL
              AND TRY_CONVERT(DECIMAL(18,4), t.' + QUOTENAME(@ColumnName) + ') IS NOT NULL
              AND (
                    (' + CASE WHEN @MinValue IS NULL THEN '1=0' ELSE
                        'TRY_CONVERT(DECIMAL(18,4), t.' + QUOTENAME(@ColumnName) + ') < TRY_CONVERT(DECIMAL(18,4), ''' + REPLACE(@MinValue,'''','''''') + ''')' END + ')
                 OR (' + CASE WHEN @MaxValue IS NULL THEN '1=0' ELSE
                        'TRY_CONVERT(DECIMAL(18,4), t.' + QUOTENAME(@ColumnName) + ') > TRY_CONVERT(DECIMAL(18,4), ''' + REPLACE(@MaxValue,'''','''''') + ''')' END + ')
                  );';
            EXEC (@SQL);
        END;

        ----------------------------------------------------------------
        -- 6) DOMAIN LIST CHECK (comma-separated allowed values)
        ----------------------------------------------------------------
        IF @Check_DomainValue = 1 AND @DomainList IS NOT NULL AND LTRIM(RTRIM(@DomainList)) <> ''
        BEGIN
            SET @SQL = '
            INSERT INTO dbo.DQ_ErrorLog
            (TemplateID, SheetID, TemplateName, SheetName, TargetTable,
             NaturalKeyValue, ColumnName, ColumnValue,
             ErrorCode, ErrorMessage, ErrorRecord)
            SELECT
                ' + CAST(@TemplateID AS VARCHAR(20)) + ',
                ' + CAST(@SheetID AS VARCHAR(20)) + ',
                ''' + REPLACE(@TemplateName,'''','''''') + ''',
                ''' + REPLACE(@SheetName,'''','''''') + ''',
                ''' + REPLACE(@TargetTable,'''','''''') + ''',
                NULL,
                ''' + REPLACE(@ColumnName,'''','''''') + ''',
                LEFT(CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(200)),200),
                ''ERR_DOMAIN'',
                ''Value not in allowed domain list'',
                (SELECT t.* FOR JSON PATH)
            FROM ' + @FullTableName + ' t
            WHERE t.' + QUOTENAME(@ColumnName) + ' IS NOT NULL
              AND NOT EXISTS (
                    SELECT 1
                    FROM STRING_SPLIT(''' + REPLACE(@DomainList,'''','''''') + ''', '','') s
                    WHERE LTRIM(RTRIM(s.value)) = LTRIM(RTRIM(CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(4000))))
              );';
            EXEC (@SQL);
        END;

        ----------------------------------------------------------------
        -- 7) FOREIGN KEY CHECK (lookup exists in reference table)
        ----------------------------------------------------------------
        IF @Check_FK = 1
           AND @FK_DB IS NOT NULL AND @FK_Schema IS NOT NULL AND @FK_Table IS NOT NULL AND @FK_Column IS NOT NULL
        BEGIN
            DECLARE @FKFull NVARCHAR(600) =
                QUOTENAME(@FK_DB) + '.' + QUOTENAME(@FK_Schema) + '.' + QUOTENAME(@FK_Table);

            SET @SQL = '
            INSERT INTO dbo.DQ_ErrorLog
            (TemplateID, SheetID, TemplateName, SheetName, TargetTable,
             NaturalKeyValue, ColumnName, ColumnValue,
             ErrorCode, ErrorMessage, ErrorRecord)
            SELECT
                ' + CAST(@TemplateID AS VARCHAR(20)) + ',
                ' + CAST(@SheetID AS VARCHAR(20)) + ',
                ''' + REPLACE(@TemplateName,'''','''''') + ''',
                ''' + REPLACE(@SheetName,'''','''''') + ''',
                ''' + REPLACE(@TargetTable,'''','''''') + ''',
                NULL,
                ''' + REPLACE(@ColumnName,'''','''''') + ''',
                LEFT(CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(200)),200),
                ''ERR_FK'',
                ''Foreign key lookup failed'',
                (SELECT t.* FOR JSON PATH)
            FROM ' + @FullTableName + ' t
            WHERE t.' + QUOTENAME(@ColumnName) + ' IS NOT NULL
              AND NOT EXISTS (
                    SELECT 1
                    FROM ' + @FKFull + ' ref
                    WHERE ref.' + QUOTENAME(@FK_Column) + ' = t.' + QUOTENAME(@ColumnName) + '
              );';
            EXEC (@SQL);
        END;

        ----------------------------------------------------------------
        -- 8) BUSINESS RULE CHECK
        -- Assumption: BusinessRuleSQL is a predicate that is TRUE for valid rows and can reference alias "t".
        ----------------------------------------------------------------
        IF @Check_BusinessRule = 1 AND @BusinessRuleSQL IS NOT NULL AND LTRIM(RTRIM(@BusinessRuleSQL)) <> ''
        BEGIN
            SET @SQL = '
            INSERT INTO dbo.DQ_ErrorLog
            (TemplateID, SheetID, TemplateName, SheetName, TargetTable,
             NaturalKeyValue, ColumnName, ColumnValue,
             ErrorCode, ErrorMessage, ErrorRecord)
            SELECT
                ' + CAST(@TemplateID AS VARCHAR(20)) + ',
                ' + CAST(@SheetID AS VARCHAR(20)) + ',
                ''' + REPLACE(@TemplateName,'''','''''') + ''',
                ''' + REPLACE(@SheetName,'''','''''') + ''',
                ''' + REPLACE(@TargetTable,'''','''''') + ''',
                NULL,
                ''' + REPLACE(@ColumnName,'''','''''') + ''',
                LEFT(CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(200)),200),
                ''ERR_BUSINESS'',
                ''Business rule failed'',
                (SELECT t.* FOR JSON PATH)
            FROM ' + @FullTableName + ' t
            WHERE NOT (' + @BusinessRuleSQL + ');';
            EXEC (@SQL);
        END;

        ----------------------------------------------------------------
        -- 9) EMAIL FORMAT CHECK
        ----------------------------------------------------------------
        IF @Check_Email = 1
        BEGIN
            SET @SQL = '
            INSERT INTO dbo.DQ_ErrorLog
            (TemplateID, SheetID, TemplateName, SheetName, TargetTable,
             NaturalKeyValue, ColumnName, ColumnValue,
             ErrorCode, ErrorMessage, ErrorRecord)
            SELECT
                ' + CAST(@TemplateID AS VARCHAR(20)) + ',
                ' + CAST(@SheetID AS VARCHAR(20)) + ',
                ''' + REPLACE(@TemplateName,'''','''''') + ''',
                ''' + REPLACE(@SheetName,'''','''''') + ''',
                ''' + REPLACE(@TargetTable,'''','''''') + ''',
                NULL,
                ''' + REPLACE(@ColumnName,'''','''''') + ''',
                LEFT(CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(200)),200),
                ''ERR_EMAIL'',
                ''Invalid email format'',
                (SELECT t.* FOR JSON PATH)
            FROM ' + @FullTableName + ' t
            WHERE t.' + QUOTENAME(@ColumnName) + ' IS NOT NULL
              AND LTRIM(RTRIM(CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(4000)))) <> ''''
              AND CAST(t.' + QUOTENAME(@ColumnName) + ' AS NVARCHAR(4000)) NOT LIKE ''%_@_%._%'';';
            EXEC (@SQL);
        END;

        ----------------------------------------------------------------
        -- next
        ----------------------------------------------------------------
        FETCH NEXT FROM rule_cursor INTO
            @TemplateID, @SheetID, @TemplateName, @SheetName,
            @TargetDB, @TargetSchema, @TargetTable,
            @ColumnName,
            @Check_NotNull, @Check_DataType, @Check_MaxLength,
            @Check_DomainValue, @Check_FK, @Check_BusinessRule,
            @IsNaturalKey,
            @Check_Range, @Check_DateFmt, @Check_Email,
            @ExpectedDataType, @MaxLength, @DomainList,
            @FK_DB, @FK_Schema, @FK_Table, @FK_Column,
            @BusinessRuleSQL, @MinValue, @MaxValue, @DateFormat;
    END;

    CLOSE rule_cursor;
    DEALLOCATE rule_cursor;

    --------------------------------------------------------------------
    -- 10) NATURAL KEY DUPLICATE CHECK (per TemplateID + SheetID)
    --------------------------------------------------------------------
    DECLARE 
        @TID INT,
        @SID INT,
        @TName VARCHAR(200),
        @SName VARCHAR(200),
        @SDB VARCHAR(200),
        @SSchema VARCHAR(200),
        @STable VARCHAR(200),
        @SheetTableName NVARCHAR(500),
        @NaturalKeyCols NVARCHAR(MAX),
        @NKValueExpr NVARCHAR(MAX);

    DECLARE sheet_cursor CURSOR FOR
    SELECT t.TemplateID, s.SheetID, t.TemplateName, s.SheetName,
           s.TargetDB, s.TargetSchema, s.TargetTable
    FROM dbo.DQ_TemplateMaster t
    JOIN dbo.DQ_SheetMaster s ON s.TemplateID = t.TemplateID AND s.IsActive = 1
    WHERE t.IsActive = 1;

    OPEN sheet_cursor;

    FETCH NEXT FROM sheet_cursor INTO
        @TID, @SID, @TName, @SName, @SDB, @SSchema, @STable;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @SheetTableName =
            QUOTENAME(@SDB) + '.' +
            QUOTENAME(@SSchema) + '.' +
            QUOTENAME(@STable);

        SELECT
            @NaturalKeyCols = STRING_AGG(QUOTENAME(ColumnName), ', '),
            @NKValueExpr = STRING_AGG(
                'ISNULL(CAST(' + QUOTENAME(ColumnName) + ' AS NVARCHAR(200)),''<NULL>'')',
                ' + ''|'' + '
            )
        FROM dbo.DQ_ColumnRules
        WHERE TemplateID = @TID
          AND SheetID = @SID
          AND IsNaturalKey = 1
          AND IsActive = 1;

        IF @NaturalKeyCols IS NOT NULL
        BEGIN
            SET @SQL = '
            WITH dups AS (
                SELECT *,
                       ROW_NUMBER() OVER (
                           PARTITION BY ' + @NaturalKeyCols + '
                           ORDER BY (SELECT NULL)
                       ) AS rn
                FROM ' + @SheetTableName + '
            )
            INSERT INTO dbo.DQ_ErrorLog
            (TemplateID, SheetID, TemplateName, SheetName, TargetTable,
             NaturalKeyValue, ColumnName, ColumnValue,
             ErrorCode, ErrorMessage, ErrorRecord)
            SELECT
                ' + CAST(@TID AS VARCHAR(20)) + ',
                ' + CAST(@SID AS VARCHAR(20)) + ',
                ''' + REPLACE(@TName,'''','''''') + ''',
                ''' + REPLACE(@SName,'''','''''') + ''',
                ''' + REPLACE(@STable,'''','''''') + ''',
                ' + @NKValueExpr + ',
                LEFT(''' + REPLACE(@NaturalKeyCols,'''','''''') + ''',200),
                NULL,
                ''ERR_DUPLICATE'',
                ''Duplicate composite natural key'',
                (SELECT d.* FOR JSON PATH)
            FROM dups d
            WHERE d.rn > 1;';
            EXEC (@SQL);
        END;

        FETCH NEXT FROM sheet_cursor INTO
            @TID, @SID, @TName, @SName, @SDB, @SSchema, @STable;
    END;

    CLOSE sheet_cursor;
    DEALLOCATE sheet_cursor;
END;
GO




--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

INSERT INTO dbo.DQ_TemplateMaster (TemplateName) VALUES ('Source data for CO - Profit center');


INSERT INTO dbo.DQ_SheetMaster (TemplateID, SheetName, TargetDB, TargetSchema, TargetTable)
VALUES (2, 'Master Record', 'BronzeDB','dbo', 'profitcentre');


INSERT INTO dbo.DQ_ColumnRules
(TemplateID,SheetID,ColumnName,ExpectedDataType,MaxLength,Check_NotNull,Check_MaxLength,Check_DataType,IsNaturalKey)
VALUES
(2,2, 'Profit Center', 'INT', 4, 1, 1, 1, 1),
(2,2,'Valid From','Date',20,1,1,0,0),
(2,2,'Valid To','Date',20,1,1,0,0),
(2,2,'Language','varchar',2,1,1,0,0),
(2,2,'Profit Center Name','varchar',20,1,1,1,0),
(2,2,'Description','varchar',40,1,1,0,0),
(2,2,'Person Responsible','varchar',20,1,1,0,0),
(2,2,'Standard Hierarchy Node','varchar',5,1,1,0,0),
(2,2,'Department','varchar',12,1,1,0,0),
(2,2,'Segment','varchar',10,1,1,0,0);

--select * from dbo.DQ_ColumnRules
--update  dbo.DQ_ColumnRules set templateid =2



INSERT INTO dq_column_metadata
(sheet_id, column_name, expected_data_type, max_length,
 check_not_null, check_length, check_duplicates, is_natural_key)
VALUES
(1, 'Profit Center', 'INT', 4, 1, 1, 1, 1),
(1,'Valid From','Date',20,1,1,0,0),
(1,'Valid To','Date',20,1,1,0,0),
(1,'Language','varchar',2,1,1,0,0),
(1,'Profit Center Name','varchar',20,1,1,1,0),
(1,'Description','varchar',40,1,1,0,0),
(1,'Person Responsible','varchar',20,1,1,0,0),
(1,'Standard Hierarchy Node','varchar',5,1,1,0,0),
(1,'Department','varchar',12,1,1,0,0),
(1,'Segment','varchar',10,1,1,0,0);


------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

truncate table dbo.DQ_ErrorLog;
exec dbo.Run_DataQualityChecks;
select * from dbo.DQ_ErrorLog;
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

