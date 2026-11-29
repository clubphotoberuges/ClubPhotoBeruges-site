# Préversion du site — Club Photo de Béruges

Cette archive contient le site statique actuel, prêt à être copié à la racine de votre dépôt GitHub local. Elle n’inclut pas encore l’outil d’ajout automatisé des thèmes de galerie : nous le préparerons séparément.

## Copier dans le dépôt

1. Décompressez cette archive directement dans le dossier local du dépôt, au même niveau que son fichier `README.md`.
2. Fusionnez les dossiers `apps`, `assets`, `data`, `documentation` et `telechargements` avec ceux du dépôt si Windows le demande.
3. Vérifiez que `index.html` se trouve à la racine du dépôt, et non dans un sous-dossier supplémentaire.

## Prévisualiser sous Windows 11

Aucune installation de Python n’est nécessaire. Double-cliquez sur `previsualiser-site.bat` : il lance un petit serveur local avec PowerShell, fourni avec Windows. Il n’installe rien et ne modifie pas la stratégie d’exécution de façon permanente.

Ouvrez ensuite cette adresse dans votre navigateur :

`http://127.0.0.1:8000/`

Laissez la fenêtre PowerShell ouverte pendant la prévisualisation. Pour arrêter le serveur, revenez dans cette fenêtre et faites `Ctrl+C`.

## Ajouter un thème à la galerie

Pour mettre à jour un dépôt qui contient déjà des thèmes, décompressez l’archive de mise à jour à la racine du dépôt et remplacez les fichiers indiqués par Windows. Cette archive ne contient pas les dossiers `themes` : vos photos existantes restent donc en place.

1. Copiez `ajouter-theme.bat`, `ajouter-theme.ps1` et `restaurer-index.bat` avec le site à la racine du dépôt local.
2. Placez directement dans un dossier les photos d’un thème, puis double-cliquez sur `ajouter-theme.bat`.
3. Choisissez ce dossier dans la fenêtre. Son nom devient le nom du thème. Les photos JPEG, PNG, BMP, TIFF et GIF qu’il contient sont converties en JPEG et réduites au besoin à **2 Mo maximum par image**. Les fichiers HEIC et les sous-dossiers ne sont pas traités. Les originaux restent dans le dossier source.
4. L’importateur crée `themes\Nom du thème\` dans le dépôt, ajoute une vignette à la galerie et permet d’ouvrir les photos en visionneuse plein écran, avec navigation au clavier ou au toucher.
5. Avant de modifier `index.html`, l’importateur en sauvegarde la version précédente dans `indexold.html`. Pour annuler l’ajout, double-cliquez sur `restaurer-index.bat` ; le dossier photo reste alors dans `themes`.

L’importateur refuse un thème dont le dossier existe déjà. Il faut donc choisir un nom de dossier distinct pour chaque nouveau thème. La photo d’accueil est sélectionnée au hasard parmi toutes les photos importées et évite, si possible, de reprendre celle de la visite précédente.

### Démarrer une nouvelle saison

Dans la fenêtre PowerShell ouverte par `ajouter-theme.bat`, choisissez l’option 2 et confirmez dans la fenêtre d’avertissement. Les vignettes disparaissent de la page et le dossier `themes` est déplacé dans une sauvegarde située à côté du dépôt local : il est donc retiré du site et ne sera pas envoyé sur GitHub avec le dépôt, tout en restant récupérable. La page précédente est aussi conservée dans `indexold.html`. Après le reset, relancez l’importateur et choisissez l’option 1 pour ajouter les thèmes de la nouvelle saison.

`restaurer-index.bat` restaure la saison précédente complète si une sauvegarde de changement de saison existe ; les thèmes ajoutés à la nouvelle saison sont eux aussi déplacés à côté du dépôt afin de ne pas les perdre. En dehors de ce cas, le script restaure simplement la page depuis `indexold.html`.

## Confidentialité

Gardez le dépôt privé et GitHub Pages désactivé pendant la préparation. Le fichier `robots.txt` et la balise `noindex` limitent l’indexation par les moteurs de recherche, mais ne protègent pas un site rendu public : toute personne ayant son adresse pourrait le consulter.

Le calendrier Google est intégré en vue « Agenda », sous forme de liste chronologique ; vérifiez que son partage autorise bien l’affichage par les visiteurs. L’accueil choisit au hasard une photo parmi celles importées dans les galeries de thèmes. La galerie est prête à accueillir les photos de la saison. Avant publication, remplacez les autres emplacements photo provisoires et complétez les informations d’exposition.
