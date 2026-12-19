-- Les clés déjà en tête de PK ou d’unicité sont couvertes.
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.Produit') AND name='IX_Produit_CategorieId')
 CREATE INDEX IX_Produit_CategorieId ON dbo.Produit(CategorieId);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.Commande') AND name='IX_Commande_ClientId')
 CREATE INDEX IX_Commande_ClientId ON dbo.Commande(ClientId);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.Commande') AND name='IX_Commande_LivraisonId')
 CREATE INDEX IX_Commande_LivraisonId ON dbo.Commande(ClientId,LivraisonId);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.Commande') AND name='IX_Commande_FacturationId')
 CREATE INDEX IX_Commande_FacturationId ON dbo.Commande(ClientId,FacturationId);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.Ligne') AND name='IX_Ligne_ProduitId')
 CREATE INDEX IX_Ligne_ProduitId ON dbo.Ligne(ProduitId);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.Paiement') AND name='IX_Paiement_CommandeId')
 CREATE INDEX IX_Paiement_CommandeId ON dbo.Paiement(CommandeId);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.Livraison') AND name='IX_Livraison_CommandeId')
 CREATE INDEX IX_Livraison_CommandeId ON dbo.Livraison(CommandeId);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.HistoriqueStatut') AND name='IX_HistoriqueStatut_CommandeId')
 CREATE INDEX IX_HistoriqueStatut_CommandeId ON dbo.HistoriqueStatut(CommandeId);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.HistoriquePrix') AND name='IX_HistoriquePrix_ProduitId')
 CREATE INDEX IX_HistoriquePrix_ProduitId ON dbo.HistoriquePrix(ProduitId);
GO
