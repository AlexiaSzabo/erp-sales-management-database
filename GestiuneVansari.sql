/*
Proiect: Gestiune Vanzari (mini ERP)
Include:
- Model relational (Clienti, Facturi, Produse, AgentVanzare)
- Constrangeri si indexuri unice
- Proceduri stocate (adaugare produs, postare factura)
- Trigger pentru gestiune automata stoc + validari
- View-uri si functie tabelara pentru raportare
*/



CREATE DATABASE GestiuneVanzari
GO

USE GestiuneVanzari
GO

CREATE TABLE Clienti (
	id_client INT IDENTITY PRIMARY KEY,
	denumire NVARCHAR(100) NOT NULL,
	cod_fiscal NVARCHAR(20) NOT NULL
);

CREATE TABLE AgentVanzare (
	id_agent INT IDENTITY PRIMARY KEY,
	nume NVARCHAR(100) NOT NULL,
	prenume NVARCHAR(100) NOT NULL
);

CREATE TABLE Produse (
	id_produs INT IDENTITY PRIMARY KEY,
	denumire NVARCHAR(100) NOT NULL,
	unitateMasura NVARCHAR(100) NOT NULL
);

CREATE TABLE Facturi (
	id_factura INT IDENTITY PRIMARY KEY,
	numar INT NOT NULL,
	data_emitere DATE NOT NULL,
	id_client INT NOT NULL,
	id_agent INT NOT NULL,
	FOREIGN KEY (id_client) REFERENCES Clienti(id_client),
	FOREIGN KEY (id_agent) REFERENCES AgentVanzare(id_agent) 
);


CREATE TABLE FacturiProduse (
	id_factura_produs INT IDENTITY PRIMARY KEY,
	id_factura INT NOT NULL,
	id_produs INT NOT NULL,
	FOREIGN KEY (id_factura) REFERENCES Facturi(id_factura),
	FOREIGN KEY (id_produs) REFERENCES Produse(id_produs),
	numarOrdine INT NOT NULL,
	pret DECIMAL (10,2) NOT NULL,
	cantitate DECIMAL(10,2) NOT NULL
);



--adaug inca o coloana pentru totalul linei 
ALTER TABLE FacturiProduse
ADD valoare_linie AS (pret * cantitate) PERSISTED;

ALTER TABLE Produse
ADD stoc DECIMAL(10,2) NOT NULL CONSTRAINT DF_Produse_Stoc DEFAULT (0),
    stoc_minim DECIMAL(10,2) NOT NULL CONSTRAINT DF_Produse_StocMin DEFAULT (0);

--adauga un status pe fiecare factura care la inceput e defaul Draft
ALTER TABLE Facturi
ADD status NVARCHAR(20) NOT NULL
    CONSTRAINT DF_Facturi_Status DEFAULT ('Draft');

--adauga un constraint pe statusul unei facturi care va putea fi doar Draft,Posted,Cancelled
ALTER TABLE Facturi
ADD CONSTRAINT CK_Facturi_Status
CHECK (status IN ('Draft','Posted','Cancelled'));


-------Inserari de date in tabel
INSERT INTO Clienti VALUES 
('denumire1','codFiscal1'),
('denumire2','codFiscal2'),
('denumire3','codFiscal3'),
('denumire4','codFiscal4'),
('denumire5','codFiscal5'),
('denumire6','codFiscal6'),
('denumire7','codFiscal7');

INSERT INTO AgentVanzare VALUES 
('nume1','prenume1'),
('nume2','prenume2'),
('nume3','prenume3'),
('nume4','prenume4'),
('nume5','prenume5'),
('nume6','prenume6'),
('nume7','prenume7');

INSERT INTO Produse VALUES 
('Shaorma', 'buc'),
('Pizza', 'buc'),
('Cola', 'litru'),
('Apa', 'litru'),
('Burger', 'buc'),
('Cartofi prajiti', 'buc'),
('Salata', 'buc');

INSERT INTO Facturi (numar, data_emitere, id_client, id_agent) VALUES
(1001, '2026-01-05', 1, 1),
(1002, '2026-01-06', 2, 2),
(1003, '2026-01-07', 3, 3),
(1004, '2026-01-08', 4, 4),
(1005, '2026-01-09', 5, 5),
(1006, '2026-01-10', 6, 6),
(1007, '2026-01-11', 7, 7);

INSERT INTO FacturiProduse (id_factura, id_produs, numarOrdine, pret, cantitate) VALUES
(1, 1, 1, 25.00, 2),   -- Factura 1: Shaorma x2
(1, 3, 2, 5.00, 3),    -- Factura 1: Cola x3
(2, 2, 1, 40.00, 1),   -- Factura 2: Pizza x1
(2, 5, 2, 20.00, 2),   -- Factura 2: Burger x2
(3, 1, 1, 25.00, 1),   -- Factura 3: Shaorma x1
(3, 4, 2, 3.00, 2),    -- Factura 3: Apa x2
(4, 6, 1, 10.00, 3),   -- Factura 4: Cartofi prajiti x3
(5, 7, 1, 15.00, 1),   -- Factura 5: Salata x1
(6, 1, 1, 25.00, 5),   -- Factura 6: Shaorma x5
(6, 2, 2, 40.00, 2),   -- Factura 6: Pizza x2
(7, 3, 1, 5.00, 6);    -- Factura 7: Cola x6


-- o factura nu ar trebui sa aiba acelasi produs de 2 ori ca linie separata
CREATE UNIQUE INDEX UX_FacturiProduse_Factura_Produs
ON FacturiProduse(id_factura, id_produs);

-- numarOrdine ar trebui sa fie unic pe factura
CREATE UNIQUE INDEX UX_FacturiProduse_Factura_Ordine
ON FacturiProduse(id_factura, numarOrdine);

UPDATE Produse
SET stoc =
	CASE denumire
		WHEN 'Shaorma' THEN 10
		WHEN 'Pizza' THEN 5
		WHEN 'Cola' THEN 20
		WHEN 'Apa' THEN 2
		WHEN 'Burger' THEN 8
		WHEN 'Cartofi prajiti' THEN 3
		WHEN 'Salata' THEN 1
		ELSE 0
	END,
	stoc_minim =
	CASE denumire
		WHEN 'Apa' THEN 2
		WHEN 'Salata' THEN 2
		ELSE 1
	END;



CREATE OR ALTER PROCEDURE dbo.AdaugaSauActualizeazaLinieFactura
	@id_factura INT,
	@id_produs INT,
	@numarOrdine INT,
	@pret DECIMAL(10,2),
	@cantitate DECIMAL(10,2)
AS
BEGIN
	SET NOCOUNT ON;

	IF @cantitate <= 0 OR @pret <= 0
		THROW 50020, 'Pretul si cantitatea trebuie sa fie pozitive.', 1;

	IF NOT EXISTS (SELECT 1 FROM Facturi WHERE id_factura=@id_factura)
		THROW 50021, 'Factura nu exista.', 1;

	IF NOT EXISTS (SELECT 1 FROM Produse WHERE id_produs=@id_produs)
		THROW 50023, 'Produsul nu exista.', 1;

	IF EXISTS (SELECT 1 FROM Facturi WHERE id_factura=@id_factura AND status <> 'Draft')
		THROW 50025, 'Factura nu este Draft.', 1;

	IF EXISTS (SELECT 1 FROM FacturiProduse WHERE id_factura=@id_factura AND id_produs=@id_produs)
	BEGIN
		UPDATE FacturiProduse
		SET cantitate = cantitate + @cantitate,
			pret = @pret
		WHERE id_factura=@id_factura AND id_produs=@id_produs;
	END
	ELSE
	BEGIN
		IF EXISTS (SELECT 1 FROM FacturiProduse WHERE id_factura=@id_factura AND numarOrdine=@numarOrdine)
			THROW 50024, 'numarOrdine exista deja pe factura.', 1;

		INSERT INTO FacturiProduse(id_factura, id_produs, numarOrdine, pret, cantitate)
		VALUES (@id_factura, @id_produs, @numarOrdine, @pret, @cantitate);
	END
END;
GO


CREATE OR ALTER PROCEDURE dbo.AdaugaProdusFactura
	@id_factura INT,
	@id_produs INT,
	@numarOrdine INT,
	@pret DECIMAL(10,2),
	@cantitate DECIMAL(10,2)
AS
BEGIN
	SET NOCOUT ON;
	EXEC dbo.AdaugaSauActualizeazaLinieFactura
		@id_factura = @id_factura,
		@id_produs = @id_produs,
		@numarOrdine = @numarOrdine,
		@pret = @pret,
		@cantitate = @cantitate;
END;
GO


--procedura stocata care posteaza factura (inchide documentul)
CREATE OR ALTER PROCEDURE dbo.PosteazaFactura
	@id_factura INT
AS
BEGIN
	SET NOCOUNT ON;

	IF NOT EXISTS (
		SELECT 1 
		FROM Facturi 
		WHERE id_factura=@id_factura
	)
	THROW 50001, 'Factura nu exista.', 1;

	IF EXISTS (
		SELECT 1 
		FROM Facturi 
		WHERE id_factura=@id_factura AND status <> 'Draft'
	)
	THROW 50002, 'Factura nu este in status Draft.', 1;

	IF NOT EXISTS (
		SELECT 1
		FROM FacturiProduse 
		WHERE id_factura=@id_factura
	)
	THROW 50003, 'Factura nu are linii.', 1;

	UPDATE Facturi
	SET status='Posted'
	WHERE id_factura=@id_factura;
END;
GO





--creeaza un trigger pentru atunci cand se adauga linie la factura, verifica si scade stocul
--face asta doar la facturile Draft, ca sa nu se modificedocumente inchise (adica cele posted sau cancelled)
CREATE OR ALTER TRIGGER trg_FacturiProduse_Stoc
ON FacturiProduse
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Nu permitem modificări dacă factura nu e Draft
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN Facturi f ON f.id_factura = i.id_factura
        WHERE f.status <> 'Draft'
    )
    BEGIN
        ROLLBACK;
        THROW 50010, 'Nu poti modifica linii pe o factura care nu este Draft.', 1;
    END

    -- Verificare stoc (doar pentru cantitatea nou adaugata)
    IF EXISTS (
        SELECT 1
        FROM inserted i
        LEFT JOIN deleted d ON d.id_factura_produs = i.id_factura_produs
        JOIN Produse p ON p.id_produs = i.id_produs
        WHERE p.stoc < (i.cantitate - ISNULL(d.cantitate, 0))
          AND (i.cantitate - ISNULL(d.cantitate, 0)) > 0
    )
    BEGIN
        ROLLBACK;
        THROW 50011, 'Stoc insuficient pentru unul dintre produse.', 1;
    END

    -- Scadere stoc doar cu diferenta de cantitate
    UPDATE p
    SET p.stoc = p.stoc - (i.cantitate - ISNULL(d.cantitate, 0))
    FROM Produse p
    JOIN inserted i ON p.id_produs = i.id_produs
    LEFT JOIN deleted d ON d.id_factura_produs = i.id_factura_produs;
END;
GO



CREATE OR ALTER VIEW vw_factura_shaorma_300 AS 
SELECT
	c.denumire AS DenumireClient,
	f.numar AS NumarFactura,
	f.data_emitere AS DataEmiterii,
	SUM(fp.pret*fp.cantitate) AS ValoareaTotala
From Facturi f
JOIN Clienti c ON f.id_client = c.id_client
JOIN FacturiProduse fp ON f.id_factura = fp.id_factura
JOIN Produse p ON fp.id_produs = p.id_produs
WHERE p.denumire = 'Shaorma'
GROUP BY c.denumire,f.numar,f.data_emitere
HAVING SUM(fp.pret * fp.cantitate) > 300;
GO






CREATE OR ALTER FUNCTION dbo.f_facturiPeLuna
(
	@An INT
)
RETURNS TABLE 
AS
RETURN
(
	SELECT 
		MONTH(f.data_emitere) AS luna,
		a.nume AS NumeAgent,
		a.prenume AS PrenumeAgent,
		SUM(fp.pret * fp.cantitate) AS ValoareTotala
	FROM Facturi f
	JOIN AgentVanzare a ON f.id_agent = a.id_agent
	JOIN FacturiProduse fp ON f.id_factura = fp.id_factura
	WHERE YEAR(f.data_emitere) = @An
	GROUP BY MONTH(f.data_emitere), a.nume, a.prenume
);
GO









--un view pentru factura completa
CREATE OR ALTER VIEW vw_FacturiDetalii AS
SELECT
	f.id_factura, f.numar, f.data_emitere,
	c.denumire AS client,
	a.nume + ' ' + a.prenume AS agent,
	fp.numarOrdine,
	p.denumire AS produs,
	fp.cantitate, fp.pret,
	fp.valoare_linie
FROM Facturi f
JOIN Clienti c ON c.id_client = f.id_client
JOIN AgentVanzare a ON a.id_agent = f.id_agent
JOIN FacturiProduse fp ON fp.id_factura = f.id_factura
JOIN Produse p ON p.id_produs = fp.id_produs;
GO


--DEMO/TESTS

-- 0) Verificare initiala: detalii factura 1 (view complet)
SELECT * 
FROM dbo.vw_FacturiDetalii
WHERE id_factura = 1
ORDER BY numarOrdine;

-- 1) Test view-ul cu shaorma > 300 (ar trebui sa returneze facturi cu Shaorma si total > 300)
SELECT * FROM dbo.vw_factura_shaorma_300;

-- 2) Test functia facturi pe luna (pe 2026)
SELECT * FROM dbo.f_facturiPeLuna(2026)
ORDER BY luna, NumeAgent, PrenumeAgent;

-- 3) Test procedura: adaug linie noua pe factura 1 (INSERT)
--    si verific ca stocul scade prin trigger
UPDATE Produse SET stoc = 10 WHERE id_produs = 4; -- reset stoc Apa pentru demo

SELECT id_produs, denumire, stoc FROM Produse WHERE id_produs = 4;


EXEC dbo.AdaugaProdusFactura
	@id_factura = 1,
	@id_produs = 4,
	@numarOrdine = 3,
	@pret = 3.00,
	@cantitate = 1;

SELECT * 
FROM vw_FacturiDetalii
WHERE id_factura = 1
ORDER BY numarOrdine;

SELECT id_produs, denumire, stoc FROM Produse WHERE id_produs = 4; -- stoc trebuie sa fi scazut cu 1

-- 4) Test procedura: adaug acelasi produs din nou si atunci face UPDATE (cantitate +)
--    triggerul trebuie sa scada stoc doar cu diferenta (inca 1)
EXEC dbo.AdaugaProdusFactura
	@id_factura = 1,
	@id_produs = 4,
	@numarOrdine = 3,
	@pret = 3.00,
	@cantitate = 1;

SELECT * 
FROM vw_FacturiDetalii
WHERE id_factura = 1 AND produs = 'Apa'
ORDER BY numarOrdine;

SELECT id_produs, denumire, stoc FROM Produse WHERE id_produs = 4;

-- 5) Test index unic pe (id_factura, numarOrdine)
--    incerc sa inserez un produs nou cu acelasi numarOrdine deja folosit pe factura 1 -> trebuie eroare 50024
BEGIN TRY
	EXEC dbo.AdaugaProdusFactura
		@id_factura = 1,
		@id_produs = 5,       -- Burger
		@numarOrdine = 1,     -- 1 e deja folosit pe factura 1
		@pret = 20.00,
		@cantitate = 1;
END TRY
BEGIN CATCH
	SELECT ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- 6) Test index unic pe (id_factura, id_produs)
--    asta nu trebuie sa faca INSERT duplicat, ci UPDATE (procedura face update cand produsul exista)
--    Re-adaug Shaorma pe factura 1 si se face UPDATE cantitate
EXEC dbo.AdaugaProdusFactura
	@id_factura = 1,
	@id_produs = 1,      -- Shaorma deja exista pe factura 1
	@numarOrdine = 1,
	@pret = 25.00,
	@cantitate = 1;

SELECT * 
FROM vw_FacturiDetalii
WHERE id_factura = 1 AND produs = 'Shaorma';

-- 7) Test trigger: stoc insuficient (trebuie rollback + eroare 50011)
--    Apa ar trebui sa aiba acum stoc mic (initial 2, am consumat 2 in testele de mai sus)
BEGIN TRY
	EXEC dbo.AdaugaProdusFactura
		@id_factura = 1,
		@id_produs = 4,      -- Apa
		@numarOrdine = 99,
		@pret = 3.00,
		@cantitate = 10;     -- peste stoc
END TRY
BEGIN CATCH
	SELECT ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- Verific ca NU s-a inserat linia (rollback)
SELECT * 
FROM vw_FacturiDetalii
WHERE id_factura = 1 AND produs = 'Apa'
ORDER BY numarOrdine;

-- 8) Test PosteazaFactura: posteaza factura 1 (Draft - Posted)
EXEC dbo.PosteazaFactura @id_factura = 1;

SELECT id_factura, status
FROM Facturi
WHERE id_factura = 1;

-- 9) Test ca dupa postare nu mai poti modifica linii (trigger + validare procedura)
BEGIN TRY
	EXEC dbo.AdaugaProdusFactura
		@id_factura = 1,
		@id_produs = 2,      -- Pizza
		@numarOrdine = 100,
		@pret = 40.00,
		@cantitate = 1;
END TRY
BEGIN CATCH
	SELECT ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- 10) Test PosteazaFactura: cazuri de eroare
-- 10.1 Factura inexistenta
BEGIN TRY
	EXEC dbo.PosteazaFactura @id_factura = 999;
END TRY
BEGIN CATCH
	SELECT ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- 10.2 Factura deja Posted (repostare)
BEGIN TRY
	EXEC dbo.PosteazaFactura @id_factura = 1;
END TRY
BEGIN CATCH
	SELECT ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;


-- 11) Test validari: pret/cantitate negative (trebuie eroare 50020)
BEGIN TRY
	EXEC dbo.AdaugaProdusFactura
		@id_factura = 2,
		@id_produs = 2,
		@numarOrdine = 10,
		@pret = -1,
		@cantitate = 1;
END TRY
BEGIN CATCH
	SELECT ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- 12) Test produs inexistent (trebuie eroare 50023)
BEGIN TRY
	EXEC dbo.AdaugaProdusFactura
		@id_factura = 2,
		@id_produs = 999,
		@numarOrdine = 10,
		@pret = 10,
		@cantitate = 1;
END TRY
BEGIN CATCH
	SELECT ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;