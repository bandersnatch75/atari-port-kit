# Modules : code eprouve dans Beast, a adapter

Copies telles quelles de `~/Projets/beast-falcon` (v0.3), et pour `disquettes/` de
`~/Projets/beast-ste-1m` (v0.5). Ils marchent dans Beast, mais dependent de son code (noms,
constantes, paquets). Pour un nouveau portage : copier ce qui sert, adapter, puis remonter la
version generalisee dans `template/` (voir FRAMEWORK.md, section 13).

## son-paula/ : musique d'origine Amiga sur Falcon (DSP) et TT (68030)
- `son.i` : lecteur d'origine (68000) execute a la VBL, fausse Paula en memoire, demandes
  (musique, bruitage, arret), envoi de l'etat des 8 voix au DSP, `son_patcher` (corrections des
  acces materiel : **table propre au lecteur de David Whittaker**, a refaire pour un autre).
- `son.a56` : DSP56001, 8 voix reechantillonnees a 32780 Hz, boucles, volume, mixage. Generique
  (imitation de Paula).
- `son_tt.i` : TT, mixage par le 68030 vers le son DMA 8 bits. Generique (meme etat des voix).
- `son.py` : reference (le lecteur dans machine68k, Paula en Python -> WAV).
- `son.md` : le detail (choix, correctifs, mesures, pieges).
Dependances : `falcon.i` (`vider_caches`, `machine_tt`), banques generees par `make_assets.py son`
de Beast (a ecrire pour le nouveau jeu).

## paquets/ : un .DAT par tableau, charge pendant l'ecran de chargement
- `pack.py` : fichier "BPAK" (fichiers + table des pointeurs), compresse par `build/lzb`, et son
  `.i` (`pack_<nom>`, pointeurs `dat_<fichier>`, tailles 14 Mo / 4 Mo).
- `paquets.i` : lecture par morceaux a chaque VBL, decompression par tranches, remise en place
  (format etendu), calcul des versions decalees (`gen_morceau`), version 4 Mo (`mem4`).
  **Lie a Beast** : liste des paquets, places dans le tampon (plaine + attract mode), CIEL4.DAT.
- `decalages.py` : versions decalees retirees des fichiers et recalculees (verifie en numpy).
- `dessin4.i`, `memoire-4mo.md` : decalage au dessin pour la version 4 Mo.
Version simple deja dans le squelette : `template/src/lzb.i` (`lzb_charger`, d'un coup).

## amiga-analyse/ : analyser un jeu Amiga
- `rdisasm.py` (desassemblage recursif avec labels), `copper.py` (copperlist), `etat.py` (etat
  FS-UAE .uss -> chip RAM), `amiga_screen.py` (ecran reconstruit : dual playfield, sprites),
  `compare_etat.py` (capture Falcon contre etat Amiga), `bytekiller.py`, `memimage.py`,
  `amiga.sh` (FS-UAE sans Launcher, version Beast). Chemins et adresses de Beast a adapter.

## tests-materiel/ : les documents de Beast, en exemple
- `tests-materiel.md` complet (sections A-T, points CT60 G-a a G-h), `experience-copper.md`
  (experiences raster sous Hatari), `optimisation.md` (journal d'optimisation : etapes, mesures,
  essais abandonnes). Modeles de ton et de precision pour les docs d'un nouveau portage.

## disquettes/ : un jeu sur plusieurs disquettes (Beast STE 1 Mo, `~/Projets/beast-ste-1m`)
- `disquettes.py` : images `.ST` de 800 Ko (80 pistes, 2 faces, 10 secteurs, FAT12), une par disquette, numero de
  serie dans le secteur de demarrage, fichiers pris dans une liste de dossiers. **Lie a Beast** : la liste
  `DISQUES` (repartition des fichiers).
- `compacte_prg.py` : PRG qui se decompacte lui-meme (decompacteur 68000 assemble par vasm, flux lzm). **Lie** : la
  routine `_lzm_depack` lue dans `src/lzm.s` et l'outil `build/lzm` de beast-ste (a remplacer par lzb du squelette).
- `disque.s` : changement de support force pour le GEMDOS (vecteurs `hdv_*`, `Dfree`) : generique, 68000.
- `disque_attendre.inl` : `ouvrir()` et la demande de disquette (C++ AGT : message dans l'ecran de chargement ou
  sur ecran noir, `Floprd` du secteur de demarrage toutes les 25 VBL). **Lie** a l'affichage de Beast STE.
- `disquettes.md` : repartition, mecanisme, tests sous Hatari (`--fastfdc off`, `setopt --disk-a`), mesures.
