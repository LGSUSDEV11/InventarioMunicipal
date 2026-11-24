-- Ejecutar UNA VEZ en SQL Server (misma base que usa MSSQL_DATABASE_NAME).
-- La app sincroniza por nombre de usuario, así que id_usuario puede diferir entre motores.
IF OBJECT_ID('dbo.usuarios', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.usuarios (
        id_usuario INT IDENTITY(1,1) PRIMARY KEY,
        usuario    VARCHAR(50)  NOT NULL UNIQUE,
        password   VARCHAR(255) NOT NULL,
        rol        VARCHAR(30)  NOT NULL,
        estado     VARCHAR(10)  NOT NULL DEFAULT 'Activo'
    );
END
ELSE
BEGIN
    ALTER TABLE dbo.usuarios ALTER COLUMN password VARCHAR(255) NOT NULL;
END
