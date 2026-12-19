-- Tables métier et intégrité référentielle. Dates en UTC, montants en MAD.
IF OBJECT_ID('dbo.Client','U') IS NULL
CREATE TABLE dbo.Client (
    Id int IDENTITY(1,1) NOT NULL,
    Email nvarchar(254) NOT NULL,
    Nom nvarchar(100) NOT NULL,
    CreeLe datetime2(0) NOT NULL CONSTRAINT DF_Client_CreeLe DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_Client PRIMARY KEY (Id),
    CONSTRAINT UQ_Client_Email UNIQUE (Email),
    CONSTRAINT CK_Client_Email CHECK (Email LIKE N'_%@_%._%' AND Email NOT LIKE N'% %')
) ON FG_Commerce;
GO

IF OBJECT_ID('dbo.Adresse','U') IS NULL
CREATE TABLE dbo.Adresse (
    Id int IDENTITY(1,1) NOT NULL,
    ClientId int NOT NULL,
    Rue nvarchar(150) NOT NULL,
    Ville nvarchar(80) NOT NULL,
    CodePostal varchar(12) NOT NULL,
    CONSTRAINT PK_Adresse PRIMARY KEY (Id),
    CONSTRAINT UQ_Adresse_ClientId_Id UNIQUE (ClientId,Id),
    CONSTRAINT CK_Adresse_Champs CHECK (LEN(TRIM(Rue))>0 AND LEN(TRIM(Ville))>0 AND LEN(TRIM(CodePostal))>0),
    CONSTRAINT FK_Adresse_ClientId FOREIGN KEY (ClientId) REFERENCES dbo.Client(Id)
) ON FG_Commerce;
GO

IF OBJECT_ID('dbo.Categorie','U') IS NULL
CREATE TABLE dbo.Categorie (
    Id int IDENTITY(1,1) NOT NULL,
    ParentId int NULL,
    Nom nvarchar(100) NOT NULL,
    CONSTRAINT PK_Categorie PRIMARY KEY (Id),
    CONSTRAINT UQ_Categorie_ParentId_Nom UNIQUE (ParentId,Nom),
    CONSTRAINT CK_Categorie_Parent CHECK (ParentId<>Id),
    CONSTRAINT FK_Categorie_ParentId FOREIGN KEY (ParentId) REFERENCES dbo.Categorie(Id)
) ON FG_Commerce;
GO

IF OBJECT_ID('dbo.Produit','U') IS NULL
CREATE TABLE dbo.Produit (
    Id int IDENTITY(1,1) NOT NULL,
    CategorieId int NOT NULL,
    Reference varchar(40) NOT NULL,
    Nom nvarchar(100) NOT NULL,
    PrixHT decimal(12,2) NOT NULL,
    TVA decimal(5,2) NOT NULL,
    Stock int NOT NULL CONSTRAINT DF_Produit_Stock DEFAULT (0),
    Seuil int NOT NULL CONSTRAINT DF_Produit_Seuil DEFAULT (5),
    Actif bit NOT NULL CONSTRAINT DF_Produit_Actif DEFAULT (1),
    CONSTRAINT PK_Produit PRIMARY KEY (Id),
    CONSTRAINT UQ_Produit_Reference UNIQUE (Reference),
    CONSTRAINT CK_Produit_Tarif CHECK (PrixHT>0 AND TVA BETWEEN 0 AND 100),
    CONSTRAINT CK_Produit_Stock CHECK (Stock>=0 AND Seuil>=0),
    CONSTRAINT FK_Produit_CategorieId FOREIGN KEY (CategorieId) REFERENCES dbo.Categorie(Id)
) ON FG_Commerce;
GO

IF OBJECT_ID('dbo.Commande','U') IS NULL
CREATE TABLE dbo.Commande (
    Id int IDENTITY(1,1) NOT NULL,
    ClientId int NOT NULL,
    LivraisonId int NOT NULL,
    FacturationId int NOT NULL,
    CommandeLe datetime2(0) NOT NULL CONSTRAINT DF_Commande_CommandeLe DEFAULT (SYSUTCDATETIME()),
    Statut varchar(12) NOT NULL CONSTRAINT DF_Commande_Statut DEFAULT ('ATTENTE'),
    CONSTRAINT PK_Commande PRIMARY KEY (Id),
    CONSTRAINT CK_Commande_Statut CHECK (Statut IN ('ATTENTE','PAYEE','PREPAREE','EXPEDIEE','LIVREE','ANNULEE')),
    CONSTRAINT FK_Commande_ClientId FOREIGN KEY (ClientId) REFERENCES dbo.Client(Id),
    CONSTRAINT FK_Commande_LivraisonId FOREIGN KEY (ClientId,LivraisonId) REFERENCES dbo.Adresse(ClientId,Id),
    CONSTRAINT FK_Commande_FacturationId FOREIGN KEY (ClientId,FacturationId) REFERENCES dbo.Adresse(ClientId,Id)
) ON FG_Commerce;
GO

IF OBJECT_ID('dbo.Ligne','U') IS NULL
CREATE TABLE dbo.Ligne (
    CommandeId int NOT NULL,
    ProduitId int NOT NULL,
    Quantite int NOT NULL,
    PrixHT decimal(12,2) NOT NULL,
    TVA decimal(5,2) NOT NULL,
    MontantTTC AS CONVERT(decimal(18,2),ROUND(Quantite*PrixHT*(1+TVA/100.0),2)) PERSISTED,
    CONSTRAINT PK_Ligne PRIMARY KEY (CommandeId,ProduitId),
    CONSTRAINT CK_Ligne_Quantite CHECK (Quantite>0),
    CONSTRAINT CK_Ligne_Tarif CHECK (PrixHT>0 AND TVA BETWEEN 0 AND 100),
    CONSTRAINT FK_Ligne_CommandeId FOREIGN KEY (CommandeId) REFERENCES dbo.Commande(Id),
    CONSTRAINT FK_Ligne_ProduitId FOREIGN KEY (ProduitId) REFERENCES dbo.Produit(Id)
) ON FG_Commerce;
GO

IF OBJECT_ID('dbo.Paiement','U') IS NULL
CREATE TABLE dbo.Paiement (
    Id int IDENTITY(1,1) NOT NULL,
    CommandeId int NOT NULL,
    Reference varchar(80) NOT NULL,
    TypeOp varchar(15) NOT NULL,
    Montant decimal(18,2) NOT NULL,
    PayeLe datetime2(0) NOT NULL CONSTRAINT DF_Paiement_PayeLe DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_Paiement PRIMARY KEY (Id),
    CONSTRAINT UQ_Paiement_Reference UNIQUE (Reference),
    CONSTRAINT CK_Paiement_Operation CHECK (TypeOp IN ('ACCEPTE','REFUSE','REMBOURSE') AND Montant>0),
    CONSTRAINT FK_Paiement_CommandeId FOREIGN KEY (CommandeId) REFERENCES dbo.Commande(Id)
) ON FG_Commerce;
GO

IF OBJECT_ID('dbo.Livraison','U') IS NULL
CREATE TABLE dbo.Livraison (
    Id int IDENTITY(1,1) NOT NULL,
    CommandeId int NOT NULL,
    Transporteur nvarchar(80) NOT NULL,
    Suivi varchar(80) NOT NULL,
    ExpedieLe datetime2(0) NOT NULL CONSTRAINT DF_Livraison_ExpedieLe DEFAULT (SYSUTCDATETIME()),
    LivreLe datetime2(0) NULL,
    CONSTRAINT PK_Livraison PRIMARY KEY (Id),
    CONSTRAINT UQ_Livraison_Transporteur_Suivi UNIQUE (Transporteur,Suivi),
    CONSTRAINT CK_Livraison_Dates CHECK (LivreLe>=ExpedieLe),
    CONSTRAINT FK_Livraison_CommandeId FOREIGN KEY (CommandeId) REFERENCES dbo.Commande(Id)
) ON FG_Commerce;
GO

IF OBJECT_ID('dbo.HistoriqueStatut','U') IS NULL
CREATE TABLE dbo.HistoriqueStatut (
    Id int IDENTITY(1,1) NOT NULL,
    CommandeId int NOT NULL,
    Ancien varchar(12) NULL,
    Nouveau varchar(12) NOT NULL,
    ModifieLe datetime2(0) NOT NULL CONSTRAINT DF_HistoriqueStatut_ModifieLe DEFAULT (SYSUTCDATETIME()),
    Auteur sysname NOT NULL CONSTRAINT DF_HistoriqueStatut_Auteur DEFAULT (USER_NAME()),
    CONSTRAINT PK_HistoriqueStatut PRIMARY KEY (Id),
    CONSTRAINT CK_HistoriqueStatut_Variation CHECK (Ancien<>Nouveau),
    CONSTRAINT FK_HistoriqueStatut_CommandeId FOREIGN KEY (CommandeId) REFERENCES dbo.Commande(Id)
) ON FG_Commerce;
GO

IF OBJECT_ID('dbo.HistoriquePrix','U') IS NULL
CREATE TABLE dbo.HistoriquePrix (
    Id int IDENTITY(1,1) NOT NULL,
    ProduitId int NOT NULL,
    Ancien decimal(12,2) NOT NULL,
    Nouveau decimal(12,2) NOT NULL,
    ModifieLe datetime2(0) NOT NULL CONSTRAINT DF_HistoriquePrix_ModifieLe DEFAULT (SYSUTCDATETIME()),
    Auteur sysname NOT NULL CONSTRAINT DF_HistoriquePrix_Auteur DEFAULT (USER_NAME()),
    CONSTRAINT PK_HistoriquePrix PRIMARY KEY (Id),
    CONSTRAINT CK_HistoriquePrix_Variation CHECK (Ancien<>Nouveau),
    CONSTRAINT FK_HistoriquePrix_ProduitId FOREIGN KEY (ProduitId) REFERENCES dbo.Produit(Id)
) ON FG_Commerce;
GO
