-- AtlasBoutique | Changements réels uniquement, quel que soit le nombre
-- de lignes de l'instruction. Auteur = principal effectif de la base.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER dbo.trCommandeStatut
ON dbo.Commande AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(Statut) RETURN;

    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        LEFT JOIN deleted AS d ON d.Id = i.Id
        WHERE (d.Id IS NULL AND i.Statut <> 'ATTENTE')
           OR (d.Id IS NOT NULL AND d.Statut <> i.Statut AND NOT (
                   (d.Statut = 'ATTENTE'  AND i.Statut IN ('PAYEE','ANNULEE'))
                OR (d.Statut = 'PAYEE'    AND i.Statut IN ('PREPAREE','ANNULEE'))
                OR (d.Statut = 'PREPAREE' AND i.Statut IN ('EXPEDIEE','ANNULEE'))
                OR (d.Statut = 'EXPEDIEE' AND i.Statut = 'LIVREE')
           ))
    )
        THROW 51007, N'Transition de commande interdite.', 1;

    INSERT dbo.HistoriqueStatut(CommandeId, Ancien, Nouveau, ModifieLe, Auteur)
    SELECT i.Id, d.Statut, i.Statut,
           CASE WHEN d.Id IS NULL THEN i.CommandeLe ELSE SYSUTCDATETIME() END, USER_NAME()
    FROM inserted AS i
    LEFT JOIN deleted AS d ON d.Id = i.Id
    WHERE d.Id IS NULL OR d.Statut <> i.Statut;
END;
GO
CREATE OR ALTER TRIGGER dbo.trProduitPrix
ON dbo.Produit AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(PrixHT) RETURN;

    INSERT dbo.HistoriquePrix(ProduitId, Ancien, Nouveau, ModifieLe, Auteur)
    SELECT i.Id, d.PrixHT, i.PrixHT, SYSUTCDATETIME(), USER_NAME()
    FROM inserted AS i
    JOIN deleted AS d ON d.Id = i.Id
    WHERE i.PrixHT <> d.PrixHT;
END;
GO
