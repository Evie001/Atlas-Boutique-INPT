-- AtlasBoutique | API transactionnelle. L'appelant transmet un panier typé.
-- Le compte du site ne reçoit aucun accès direct aux tables. Il doit associer
-- @ClientId à l'identité authentifiée, sans se fier à une valeur du navigateur.
-- En cas d'échec, la transaction entière, même englobante, est annulée.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER PROCEDURE dbo.Commander
    @ClientId int, @LivraisonId int, @FacturationId int,
    @Panier dbo.Panier READONLY, @CommandeId int OUTPUT
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    SET @CommandeId = NULL;
    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM @Panier)
           OR EXISTS (SELECT 1 FROM @Panier WHERE Quantite <= 0 OR Quantite IS NULL)
            THROW 51001, N'Panier vide ou quantité invalide.', 1;

        DECLARE @Articles TABLE (
            ProduitId int PRIMARY KEY, Quantite int,
            PrixHT decimal(12,2), TVA decimal(5,2)
        );
        BEGIN TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM dbo.Adresse WHERE Id = @LivraisonId AND ClientId = @ClientId)
           OR NOT EXISTS (SELECT 1 FROM dbo.Adresse WHERE Id = @FacturationId AND ClientId = @ClientId)
            THROW 51002, N'Une adresse ne correspond pas au client.', 1;

        -- Le test et la réservation font partie de la MÊME écriture.
        -- Un second acheteur attend puis teste le stock mis à jour. OUTPUT
        -- fige le tarif de cette réservation, sans nouvelle lecture du catalogue.
        UPDATE p WITH (UPDLOCK)
        SET Stock = p.Stock - q.Quantite
        OUTPUT inserted.Id, q.Quantite, inserted.PrixHT, inserted.TVA
            INTO @Articles(ProduitId, Quantite, PrixHT, TVA)
        FROM dbo.Produit AS p
        JOIN @Panier AS q ON q.ProduitId = p.Id
        WHERE p.Actif = 1 AND p.Stock >= q.Quantite;

        IF (SELECT COUNT(*) FROM @Articles) <> (SELECT COUNT(*) FROM @Panier)
            THROW 51003, N'Produit retiré, inconnu ou stock insuffisant. Panier annulé.', 1;

        INSERT dbo.Commande(ClientId, LivraisonId, FacturationId, Statut)
        VALUES (@ClientId, @LivraisonId, @FacturationId, 'ATTENTE');
        SET @CommandeId = CONVERT(int, SCOPE_IDENTITY());

        INSERT dbo.Ligne(CommandeId, ProduitId, Quantite, PrixHT, TVA)
        SELECT @CommandeId, ProduitId, Quantite, PrixHT, TVA FROM @Articles;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        SET @CommandeId = NULL;
        THROW;
    END CATCH;
END;
GO
-- Après validation du prestataire, conserver seulement sa référence unique.
-- Aucun remboursement automatique : une opération externe confirmée est nécessaire.
CREATE OR ALTER PROCEDURE dbo.Payer
    @CommandeId int, @Reference varchar(80), @TypeOp varchar(15), @Montant decimal(18,2)
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    BEGIN TRY
        IF @Montant IS NULL OR @Montant <= 0 OR NULLIF(TRIM(@Reference), '') IS NULL
           OR @TypeOp IS NULL OR @TypeOp NOT IN ('ACCEPTE', 'REFUSE', 'REMBOURSE')
            THROW 51004, N'Opération, référence ou montant invalide.', 1;
        DECLARE @Etat varchar(12), @Net decimal(24,2), @Du decimal(24,2);
        BEGIN TRANSACTION;
        -- Sérialiser sur l'en-tête avant de recalculer le cumul, y compris
        -- quand aucun paiement n'existe encore pour cette commande.
        SELECT @Etat = Statut FROM dbo.Commande WITH (UPDLOCK, HOLDLOCK) WHERE Id = @CommandeId;
        IF @Etat IS NULL
            OR (@TypeOp = 'REMBOURSE' AND @Etat NOT IN ('ANNULEE','LIVREE'))
            OR (@TypeOp <> 'REMBOURSE' AND @Etat <> 'ATTENTE')
            THROW 51005, N'Commande introuvable ou statut incompatible avec cette opération.', 1;

        SELECT @Net = NetPaye, @Du = ResteDu FROM dbo.fnSolde(@CommandeId);
        IF (@TypeOp = 'REMBOURSE' AND @Montant > @Net)
           OR (@TypeOp <> 'REMBOURSE' AND @Montant > @Du)
            THROW 51006, N'Montant supérieur au solde disponible.', 1;
        INSERT dbo.Paiement(CommandeId, Reference, TypeOp, Montant)
        VALUES (@CommandeId, @Reference, @TypeOp, @Montant);

        IF @TypeOp = 'ACCEPTE' AND @Montant = @Du
            UPDATE dbo.Commande SET Statut = 'PAYEE' WHERE Id = @CommandeId;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE dbo.Preparer @CommandeId int
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.Commande SET Statut = 'PREPAREE'
        WHERE Id = @CommandeId AND Statut = 'PAYEE';
        IF @@ROWCOUNT <> 1
            THROW 51005, N'Seule une commande payée peut être préparée.', 1;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE dbo.Expedier
    @CommandeId int, @Transporteur nvarchar(80), @Suivi varchar(80), @LivraisonId int OUTPUT
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    SET @LivraisonId = NULL;
    BEGIN TRY
        IF NULLIF(TRIM(@Transporteur), '') IS NULL OR NULLIF(TRIM(@Suivi), '') IS NULL
            THROW 51008, N'Transporteur et suivi requis.', 1;
        DECLARE @Etat varchar(12);
        BEGIN TRANSACTION;
        SELECT @Etat = Statut FROM dbo.Commande WITH (UPDLOCK, HOLDLOCK) WHERE Id = @CommandeId;
        IF @Etat IS NULL OR @Etat NOT IN ('PREPAREE', 'EXPEDIEE')
           OR EXISTS (SELECT 1 FROM dbo.Livraison WHERE CommandeId = @CommandeId AND LivreLe IS NOT NULL)
            THROW 51005, N'Expédition interdite avant préparation ou après une première réception.', 1;
        INSERT dbo.Livraison(CommandeId, Transporteur, Suivi, ExpedieLe)
        VALUES (@CommandeId, @Transporteur, @Suivi, SYSUTCDATETIME());
        SET @LivraisonId = CONVERT(int, SCOPE_IDENTITY());
        IF @Etat = 'PREPAREE'
            UPDATE dbo.Commande SET Statut = 'EXPEDIEE' WHERE Id = @CommandeId;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        SET @LivraisonId = NULL;
        THROW;
    END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE dbo.Livrer @LivraisonId int
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    BEGIN TRY
        DECLARE @CommandeId int;
        BEGIN TRANSACTION;
        SELECT @CommandeId = CommandeId FROM dbo.Livraison WHERE Id = @LivraisonId;
        IF NOT EXISTS (SELECT 1 FROM dbo.Commande WITH (UPDLOCK, HOLDLOCK)
                       WHERE Id = @CommandeId AND Statut = 'EXPEDIEE')
            THROW 51005, N'Aucune commande en cours de livraison pour ce colis.', 1;
        UPDATE dbo.Livraison SET LivreLe = SYSUTCDATETIME()
        WHERE Id = @LivraisonId AND CommandeId = @CommandeId AND LivreLe IS NULL;
        IF @@ROWCOUNT <> 1
            THROW 51005, N'Colis déjà livré ou introuvable.', 1;
        -- Un colis reçu sur deux n'est pas une livraison complète.
        IF NOT EXISTS (SELECT 1 FROM dbo.Livraison WHERE CommandeId = @CommandeId AND LivreLe IS NULL)
            UPDATE dbo.Commande SET Statut = 'LIVREE' WHERE Id = @CommandeId;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE dbo.Annuler @CommandeId int
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        -- L'écriture conditionnelle rend impossible une double restitution.
        UPDATE dbo.Commande SET Statut = 'ANNULEE'
        WHERE Id = @CommandeId AND Statut IN ('ATTENTE','PAYEE','PREPAREE');
        IF @@ROWCOUNT <> 1
            THROW 51005, N'Annulation impossible ou déjà effectuée.', 1;
        UPDATE p SET Stock = p.Stock + l.Quantite
        FROM dbo.Produit AS p
        JOIN dbo.Ligne AS l ON l.ProduitId = p.Id
        WHERE l.CommandeId = @CommandeId;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
-- Interfaces de saisie à une seule écriture atomique.
CREATE OR ALTER PROCEDURE dbo.CreerClient
    @Email nvarchar(254), @Nom nvarchar(100), @ClientId int OUTPUT
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    SET @ClientId = NULL;
    IF NULLIF(TRIM(@Nom), N'') IS NULL THROW 51008, N'Nom requis.', 1;
    INSERT dbo.Client(Email, Nom) VALUES (LOWER(TRIM(@Email)), TRIM(@Nom));
    SET @ClientId = CONVERT(int, SCOPE_IDENTITY());
END;
GO
-- Les anciennes commandes conservent leurs coordonnées.
CREATE OR ALTER PROCEDURE dbo.AjouterAdresse
    @ClientId int, @Rue nvarchar(150), @Ville nvarchar(80),
    @CodePostal varchar(12), @AdresseId int OUTPUT
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    SET @AdresseId = NULL;
    INSERT dbo.Adresse(ClientId, Rue, Ville, CodePostal)
    VALUES (@ClientId, TRIM(@Rue), TRIM(@Ville), TRIM(@CodePostal));
    SET @AdresseId = CONVERT(int, SCOPE_IDENTITY());
END;
GO
CREATE OR ALTER PROCEDURE dbo.SuiviClient @ClientId int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Id, CommandeLe, Statut, TotalTTC, NetPaye
    FROM dbo.vCommandes WHERE ClientId = @ClientId ORDER BY CommandeLe DESC, Id DESC;
    SELECT h.CommandeId, h.Ancien, h.Nouveau, h.ModifieLe
    FROM dbo.HistoriqueStatut AS h
    JOIN dbo.Commande AS c ON c.Id = h.CommandeId
    WHERE c.ClientId = @ClientId ORDER BY h.CommandeId DESC, h.ModifieLe, h.Id;
    SELECT l.CommandeId, l.Transporteur, l.Suivi, l.ExpedieLe, l.LivreLe
    FROM dbo.Livraison AS l
    JOIN dbo.Commande AS c ON c.Id = l.CommandeId
    WHERE c.ClientId = @ClientId ORDER BY l.CommandeId DESC, l.Id;
END;
GO
CREATE OR ALTER PROCEDURE dbo.FicheClient @Email nvarchar(254)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT c.Id AS ClientId, c.Nom, c.Email, v.Id AS CommandeId, v.CommandeLe,
           v.Statut, v.TotalTTC, v.NetPaye
    FROM dbo.Client AS c
    LEFT JOIN dbo.vCommandes AS v ON v.ClientId = c.Id
    WHERE c.Email = LOWER(TRIM(@Email)) ORDER BY v.CommandeLe DESC, v.Id DESC;
END;
GO
CREATE OR ALTER PROCEDURE dbo.EnregistrerProduit
    @CategorieId int, @Reference varchar(40), @Nom nvarchar(100),
    @PrixHT decimal(12,2), @TVA decimal(5,2), @Seuil int, @Actif bit, @ProduitId int OUTPUT
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    IF NULLIF(TRIM(@Reference), '') IS NULL OR NULLIF(TRIM(@Nom), N'') IS NULL
        THROW 51008, N'Nom et référence requis.', 1;
    IF @ProduitId IS NULL
    BEGIN
        INSERT dbo.Produit(CategorieId, Reference, Nom, PrixHT, TVA, Seuil, Actif)
        VALUES (@CategorieId, TRIM(@Reference), TRIM(@Nom), @PrixHT, @TVA, @Seuil, @Actif);
        SET @ProduitId = CONVERT(int, SCOPE_IDENTITY());
    END
    ELSE
    BEGIN
        UPDATE dbo.Produit SET CategorieId = @CategorieId, Reference = TRIM(@Reference),
            Nom = TRIM(@Nom), PrixHT = @PrixHT, TVA = @TVA, Seuil = @Seuil, Actif = @Actif
        WHERE Id = @ProduitId;
        IF @@ROWCOUNT <> 1 THROW 51008, N'Produit inconnu.', 1;
    END;
END;
GO
-- Ajouter une feuille à un parent existant préserve l'absence de cycles.
CREATE OR ALTER PROCEDURE dbo.AjouterCategorie
    @Nom nvarchar(100), @ParentId int, @CategorieId int OUTPUT
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    SET @CategorieId = NULL;
    IF NULLIF(TRIM(@Nom), N'') IS NULL THROW 51008, N'Nom de catégorie requis.', 1;
    INSERT dbo.Categorie(ParentId, Nom) VALUES (@ParentId, TRIM(@Nom));
    SET @CategorieId = CONVERT(int, SCOPE_IDENTITY());
END;
GO
CREATE OR ALTER PROCEDURE dbo.Approvisionner @ProduitId int, @Quantite int
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    IF @Quantite IS NULL OR @Quantite <= 0 THROW 51008, N'Quantité positive requise.', 1;
    UPDATE dbo.Produit SET Stock = Stock + @Quantite WHERE Id = @ProduitId;
    IF @@ROWCOUNT <> 1 THROW 51008, N'Produit inconnu.', 1;
END;
GO
