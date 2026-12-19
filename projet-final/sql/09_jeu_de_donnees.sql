-- AtlasBoutique | Import historique synthétique, arrêt des comptes au 01/01/2026 UTC.
-- Une seule transaction. Un second passage conserve les données et les essais existants.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() <> N'AtlasBoutique' THROW 52100, N'Base cible incorrecte.', 1;
IF EXISTS (SELECT 1 FROM dbo.Client)
BEGIN
    IF (SELECT COUNT_BIG(*) FROM dbo.Commande) < 100000
        THROW 52101, N'Base déjà alimentée sans historique complet. Import annulé.', 1;
    PRINT N'Historique déjà chargé. Aucune donnée remplacée.';
    RETURN;
END;

DECLARE @ident sysname, @stop nvarchar(300);
BEGIN TRY
    BEGIN TRANSACTION;
    -- Produit cartésien de cinq chiffres, sans dépendance aux catalogues système.
    CREATE TABLE #N (n int NOT NULL PRIMARY KEY);
    WITH d(i) AS (SELECT i FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) x(i))
    INSERT #N SELECT 1+a.i+10*b.i+100*c.i+1000*d.i+10000*e.i
    FROM d a CROSS JOIN d b CROSS JOIN d c CROSS JOIN d CROSS JOIN d e;

    SET IDENTITY_INSERT dbo.Client ON;
    SET @ident=N'Client';
    INSERT dbo.Client(Id,Email,Nom,CreeLe)
    SELECT n, CONCAT('client',n,'@example.invalid'),
        CONCAT(CHOOSE(1+n%8,N'Yasmine',N'Anas',N'Amine',N'Leïla',N'Nora',N'Youssef',N'Inès',N'Adam'),
        N' ',CHOOSE(1+(n/8)%7,N'Idrissi',N'Bennani',N'Mansouri',N'Tazi',N'Amrani',N'Saïdi',N'El Fassi')),
        DATEADD(day,n*37%365,CONVERT(date,'20230101'))
    FROM #N WHERE n<=10000;
    SET IDENTITY_INSERT dbo.Client OFF;
    SET @ident=NULL;

    SET IDENTITY_INSERT dbo.Adresse ON;
    SET @ident=N'Adresse';
    INSERT dbo.Adresse(Id,ClientId,Rue,Ville,CodePostal)
    SELECT n,1+(n-1)%10000,CONCAT(1+n%180,N', ',CHOOSE(1+(n/7)%4,
        N'rue des Cèdres',N'avenue des Arts',N'rue des Orangers',N'rue du Port')),
        CHOOSE(1+n%5,N'Rabat',N'Casablanca',N'Agadir',N'Tanger',N'Marrakech'),
        CHOOSE(1+n%5,'10000','20000','80000','90000','40000')
    FROM #N WHERE n<=12000;
    SET IDENTITY_INSERT dbo.Adresse OFF;
    SET @ident=NULL;

    SET IDENTITY_INSERT dbo.Categorie ON;
    SET @ident=N'Categorie';
    INSERT dbo.Categorie(Id,ParentId,Nom) VALUES
    (1,NULL,N'Bureau'),(2,NULL,N'Maison'),(3,NULL,N'Voyage'),(4,NULL,N'Loisirs'),(5,NULL,N'Cuisine'),
    (6,1,N'Carnets'),(7,1,N'Stylos'),(8,1,N'Classeurs'),(9,1,N'Trousses'),(10,1,N'Agendas'),
    (11,2,N'Lampes'),(12,2,N'Coussins'),(13,2,N'Tapis'),(14,2,N'Bougies'),(15,2,N'Rideaux'),
    (16,3,N'Sacs'),(17,3,N'Valises'),(18,3,N'Gourdes'),(19,3,N'Pochettes'),(20,3,N'Adaptateurs'),
    (21,4,N'Puzzles'),(22,4,N'Jeux de société'),(23,4,N'Ballons'),(24,4,N'Raquettes'),(25,4,N'Cerfs-volants'),
    (26,5,N'Tasses'),(27,5,N'Bols'),(28,5,N'Plateaux'),(29,5,N'Boîtes'),(30,5,N'Nappes');
    SET IDENTITY_INSERT dbo.Categorie OFF;
    SET @ident=NULL;

    -- Le stock est le solde physique disponible à la clôture de l'import.
    SET IDENTITY_INSERT dbo.Produit ON;
    SET @ident=N'Produit';
    INSERT dbo.Produit(Id,CategorieId,Reference,Nom,PrixHT,TVA,Stock,Seuil,Actif)
    SELECT n,c.Id,CONCAT('AT-',RIGHT(CONCAT('0000',n),4)),
        CONCAT(c.Nom,N' · ',CHOOSE(1+((n-1)/25)%4,N'Sable',N'Atlas',N'Azur',N'Jade'),N' ',1+(n-1)/100),
        19.90 + ((n*173)%4800)/10.0, CASE WHEN n%7=0 THEN 10 ELSE 20 END,
        CASE WHEN n>1990 THEN 0 ELSE (n*71)%250 END, 10+(n*3)%16,
        CASE WHEN n>1990 THEN 0 ELSE 1 END
    FROM #N JOIN dbo.Categorie c ON c.Id=6+(n-1)%25 WHERE n<=2000;
    SET IDENTITY_INSERT dbo.Produit OFF;
    SET @ident=NULL;
    INSERT dbo.HistoriquePrix(ProduitId,Ancien,Nouveau,ModifieLe,Auteur)
    SELECT Id,PrixHT-3,PrixHT,'20250101',N'import.catalogue' FROM dbo.Produit
    WHERE Id%10=0 AND Id<=1980;

    -- Les 96 000 premiers dossiers sont clos. Les 4 000 autres sont en cours fin décembre.
    -- Des permutations modulaires distinctes dispersent dates, clients et produits.
    -- Le verrou de schéma de la transaction isole cette reprise des écritures concurrentes.
    DISABLE TRIGGER dbo.trCommandeStatut ON dbo.Commande;
    SET IDENTITY_INSERT dbo.Commande ON;
    SET @ident=N'Commande';
    INSERT dbo.Commande(Id,ClientId,LivraisonId,FacturationId,CommandeLe,Statut)
    SELECT n,cli,CASE WHEN cli<=2000 AND n%3=0 THEN cli+10000 ELSE cli END,cli,
        DATEADD(second,(n*179)%43200+28800,DATEADD(day,jour,CONVERT(datetime2(0),'20240101'))),
        CASE WHEN n>99000 THEN 'ATTENTE' WHEN n>98000 THEN 'PAYEE'
             WHEN n>97000 THEN 'PREPAREE' WHEN n>96000 THEN 'EXPEDIEE'
             WHEN n%10=0 THEN 'ANNULEE' ELSE 'LIVREE' END
    FROM #N
    CROSS APPLY (VALUES (CASE WHEN n<=9800 THEN n ELSE 1001+(n*797%100003)%8800 END)) x(cli)
    CROSS APPLY (VALUES (CASE WHEN n<=1000 THEN n*163%530
        WHEN n<=96000 THEN (n*307%100003)%716
        WHEN n<=97000 THEN 724+n%5 WHEN n<=98000 THEN 728+n%2
        ELSE 730 END)) y(jour);
    SET IDENTITY_INSERT dbo.Commande OFF;
    SET @ident=NULL;
    ENABLE TRIGGER dbo.trCommandeStatut ON dbo.Commande;

    -- 1 à 5 références distinctes par panier. 60 % des paniers contiennent un succès.
    -- L'écart de 317 évite toute répétition sur quatre décalages modulo 1 960.
    INSERT dbo.Ligne(CommandeId,ProduitId,Quantite,PrixHT,TVA)
    SELECT c.Id,p.Id,CASE WHEN (c.Id*43+j*13)%17=0 THEN 3
                          WHEN (c.Id*97+j*11)%5=0 THEN 2 ELSE 1 END,
        p.PrixHT-CASE WHEN c.CommandeLe<'20250101' AND p.Id%10=0 THEN 3 ELSE 0 END,p.TVA
    FROM dbo.Commande c CROSS JOIN (VALUES(1),(2),(3),(4),(5)) s(j)
    JOIN dbo.Produit p ON p.Id=CASE WHEN j=1 AND (c.Id*131%100000)<60000
        THEN 1+(c.Id*131%100000)/3000
        ELSE 21+((c.Id*593%100003)+j*317)%1960 END
    WHERE j<=1+(c.Id*137%100000)/20000;

    -- Les annulations multiples de 30 ont été encaissées puis remboursées.
    -- Deux versements pour un dossier payé sur sept environ. Les centimes restent exacts.
    WITH total AS (
        SELECT CommandeId,SUM(MontantTTC) AS t FROM dbo.Ligne GROUP BY CommandeId
    )
    SELECT c.Id,c.Statut,c.CommandeLe,CAST(t AS decimal(18,2)) AS TTC,
        CAST(ROUND(t/2,2) AS decimal(18,2)) AS acompte,
        CASE WHEN c.Statut='ATTENTE' OR (c.Statut='ANNULEE' AND c.Id%30<>0) THEN 0 ELSE 1 END AS payee
    INTO #Dossier FROM dbo.Commande c JOIN total ON total.CommandeId=c.Id;

    INSERT dbo.Paiement(CommandeId,Reference,TypeOp,Montant,PayeLe)
    SELECT d.Id,CONCAT('OP-',d.Id,'-',a.code),a.op,a.valeur,DATEADD(minute,a.delai,d.CommandeLe)
    FROM #Dossier d CROSS APPLY (VALUES
     ('R','REFUSE',d.TTC,1,CASE WHEN d.Id%11=0 THEN 1 END),
     ('A','ACCEPTE',CASE WHEN d.Id%7=0 THEN acompte ELSE TTC END,3,payee),
     ('B','ACCEPTE',TTC-acompte,5,CASE WHEN payee=1 AND d.Id%7=0 THEN 1 END),
     ('C','REMBOURSE',TTC,60,CASE WHEN payee=1 AND d.Statut='ANNULEE' THEN 1 END)
    ) a(code,op,valeur,delai,actif) WHERE actif=1;

    -- Le dernier colis clôt la commande. Délais variables selon le transporteur.
    INSERT dbo.Livraison(CommandeId,Transporteur,Suivi,ExpedieLe,LivreLe)
    SELECT Id,CHOOSE(1+Id%3,N'Atlas Express',N'Rif Colis',N'Sud Transit'),
        CONCAT('SUIVI-',Id,'-',k),DATEADD(hour,24,CommandeLe),
        CASE WHEN Statut='LIVREE' THEN DATEADD(hour,48+Id%3*12+Id%13+k*2,CommandeLe) END
    FROM #Dossier CROSS JOIN (VALUES(1),(2)) x(k)
    WHERE Statut IN ('EXPEDIEE','LIVREE') AND (k=1 OR Id%17=0);

    -- Reconstruction de chaque transition avec sa date métier, y compris l'état initial.
    INSERT dbo.HistoriqueStatut(CommandeId,Ancien,Nouveau,ModifieLe,Auteur)
    SELECT d.Id,s.origine,s.cible,s.moment,N'import.ventes' FROM #Dossier d
    CROSS APPLY (VALUES
     (NULL,'ATTENTE',CommandeLe,1),
     ('ATTENTE','PAYEE',DATEADD(minute,CASE WHEN Id%7=0 THEN 5 ELSE 3 END,CommandeLe),payee),
     (CASE WHEN payee=1 THEN 'PAYEE' ELSE 'ATTENTE' END,'ANNULEE',DATEADD(minute,60,CommandeLe),
         CASE WHEN Statut='ANNULEE' THEN 1 END),
     ('PAYEE','PREPAREE',DATEADD(hour,3,CommandeLe),CASE WHEN Statut IN ('PREPAREE','EXPEDIEE','LIVREE') THEN 1 END),
     ('PREPAREE','EXPEDIEE',DATEADD(hour,24,CommandeLe),CASE WHEN Statut IN ('EXPEDIEE','LIVREE') THEN 1 END),
     ('EXPEDIEE','LIVREE',DATEADD(hour,48+Id%3*12+Id%13+CASE WHEN Id%17=0 THEN 4 ELSE 2 END,CommandeLe),
         CASE WHEN Statut='LIVREE' THEN 1 END)
    ) s(origine,cible,moment,actif) WHERE actif=1;

    IF (SELECT COUNT_BIG(*) FROM dbo.Ligne)<>300000 OR (SELECT COUNT(*) FROM dbo.Commande)<>100000
        THROW 52102, N'Volumes incohérents. Import annulé.', 1;
    DROP TABLE #N,#Dossier;
    COMMIT;
    PRINT N'Import validé : 100 000 commandes et 300 000 lignes.';
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    IF @ident IS NOT NULL
    BEGIN
        SET @stop=N'SET IDENTITY_INSERT dbo.'+QUOTENAME(@ident)+N' OFF;';
        EXEC sys.sp_executesql @stop;
    END;
    THROW;
END CATCH;
GO
