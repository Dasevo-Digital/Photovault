import hashlib
import io
import json
import os
import shutil
import subprocess
import sys
import tarfile
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import release
import server_wartung
import server_wartung_fern as fern

class Wartung(unittest.TestCase):
    def setUp(self):
        self.temp=Path(tempfile.mkdtemp(prefix='pv_wartung_'))
        self.addCleanup(release.entferne_baum,self.temp)

    def test_sicherung_prueft_inhalt_und_menge(self):
        quelle=self.temp/'quelle';quelle.mkdir();(quelle/'foto').write_bytes(b'foto')
        ziel=self.temp/'backup';fern.sichere(quelle,ziel)
        (ziel/'foto').write_bytes(b'fXto')
        with self.assertRaises(ValueError):fern.pruefe_kopie(quelle,ziel)
        (ziel/'foto').write_bytes(b'foto');(ziel/'zusaetzlich').touch()
        with self.assertRaises(ValueError):fern.pruefe_kopie(quelle,ziel)

    def test_externe_symlinks_sind_keine_vollstaendige_sicherung(self):
        if os.name=='nt':self.skipTest('Verknüpfungsrechte')
        quelle=self.temp/'quelle';quelle.mkdir();(self.temp/'extern').write_bytes(b'original')
        (quelle/'link').symlink_to(self.temp/'extern')
        with self.assertRaises(ValueError):fern.sichere(quelle,self.temp/'backup')
        self.assertEqual((self.temp/'extern').read_bytes(),b'original')

    def test_archiv_ausserhalb_wird_vor_entpacken_abgewiesen(self):
        for name in ['../../ausbruch','/absolut']:
            paket=self.temp/'paket.tar.gz'
            with tarfile.open(paket,'w:gz') as tar:
                info=tarfile.TarInfo(name);info.size=1;tar.addfile(info,io.BytesIO(b'x'))
            with self.assertRaises(ValueError):fern.entpacke(paket,self.temp/'ziel')
            self.assertFalse((self.temp/'ziel').exists())

    def test_ohne_inventarisierte_daten_keine_uebertragung(self):
        paket=self.temp/'paket';paket.write_bytes(b'paket')
        with patch('server_wartung.subprocess.run') as run:
            with self.assertRaises(SystemExit):server_wartung.aktualisieren({},paket,'1.2.3')
        run.assert_not_called()


    def test_misslungener_start_rollt_programm_und_migrierte_daten_zurueck(self):
        programm=self.temp/'app';programm.mkdir();(programm/'version').write_text('alt')
        daten=self.temp/'daten';daten.mkdir();(daten/'katalog').write_text('schema-alt')
        staging=self.temp/'staging';staging.mkdir();neu=staging/'neu';neu.mkdir();(neu/'version').write_text('neu')
        backup=self.temp/'sicherung';backup.mkdir();fern.sichere(programm,backup/'programm');fern.sichere(daten,backup/'daten')
        starts=[]
        def starte():
            v=(programm/'version').read_text();starts.append(v)
            if v=='neu':(daten/'katalog').write_text('schema-neu')
        with self.assertRaises(ValueError):
            fern.tausche_mit_rueckweg(programm,neu,daten,backup,'probe',starte=starte,stoppe=lambda:None,gesund=lambda:(programm/'version').read_text()=='alt')
        self.assertEqual(starts,['neu','alt'])
        self.assertEqual((daten/'katalog').read_text(),'schema-alt')
        self.assertEqual((backup/'daten/katalog').read_text(),'schema-alt')
        self.assertEqual((self.temp/'daten.fehlgeschlagen-probe/katalog').read_text(),'schema-neu')

    def _datenordner(self):
        daten=self.temp/'daten';(daten/'bibliotheken/konto/library/originals').mkdir(parents=True)
        (daten/'modelle').mkdir()
        (daten/'server.sqlite').write_text('server-alt');(daten/'server.schluessel').write_text('schluessel')
        (daten/'bibliotheken/konto/library.sqlite').write_text('bib-alt')
        (daten/'bibliotheken/konto/library.sqlite-wal').write_text('wal-alt')
        (daten/'bibliotheken/konto/library/ausschnitte.json').write_text('{}')
        (daten/'bibliotheken/konto/library/originals/foto.jpg').write_bytes(b'foto')
        (daten/'modelle/clip.onnx').write_bytes(b'modell')
        return daten

    def test_zustand_umfasst_datenbanken_und_kopfdateien_ohne_fotos(self):
        daten=self._datenordner()
        self.assertEqual({p.as_posix() for p in fern.zustandsdateien(daten)},{
            'server.sqlite','server.schluessel','bibliotheken/konto/library.sqlite',
            'bibliotheken/konto/library.sqlite-wal','bibliotheken/konto/library/ausschnitte.json'})
        n=fern.sichere_zustand(daten,self.temp/'zustand')
        self.assertEqual(n,5)
        self.assertFalse((self.temp/'zustand/bibliotheken/konto/library/originals').exists())
        (daten/'server.sqlite').write_text('anders')
        with self.assertRaises(ValueError):fern.pruefe_zustand(daten,self.temp/'zustand')

    def test_misslungener_start_mit_zustandssicherung_setzt_datenbanken_zurueck(self):
        programm=self.temp/'app';programm.mkdir();(programm/'version').write_text('alt')
        daten=self._datenordner()
        staging=self.temp/'staging';staging.mkdir();neu=staging/'neu';neu.mkdir();(neu/'version').write_text('neu')
        backup=self.temp/'sicherung';backup.mkdir();fern.sichere(programm,backup/'programm');fern.sichere_zustand(daten,backup/'zustand')
        bib=daten/'bibliotheken/konto'
        def starte():
            if (programm/'version').read_text()=='neu':
                (bib/'library.sqlite').write_text('bib-neu')
                (bib/'library.sqlite-shm').write_text('shm-neu')
                (daten/'server.sqlite').write_text('server-neu')
        with self.assertRaises(ValueError):
            fern.tausche_mit_rueckweg(programm,neu,daten,backup,'probe',starte=starte,stoppe=lambda:None,
                                      gesund=lambda:(programm/'version').read_text()=='alt',zustand=True)
        self.assertEqual((programm/'version').read_text(),'alt')
        self.assertEqual((bib/'library.sqlite').read_text(),'bib-alt')
        self.assertEqual((daten/'server.sqlite').read_text(),'server-alt')
        self.assertFalse((bib/'library.sqlite-shm').exists(),'die SHM der neuen Fassung ist weg')
        self.assertEqual((bib/'library/originals/foto.jpg').read_bytes(),b'foto')
        self.assertEqual((backup/'fehlgeschlagen/bibliotheken/konto/library.sqlite').read_text(),'bib-neu')

    def test_datenbankpruefung_veraendert_die_sicherung_nicht(self):
        # 3.68.0: Die Integritätsprüfung öffnete die gesicherte Datenbank an
        # Ort und Stelle; SQLite schrieb dabei in ihre -shm, und die Prüfung
        # vor dem Tausch fand eine abweichende Sicherung.
        import sqlite3
        daten=self.temp/'daten';(daten/'bibliotheken/konto').mkdir(parents=True)
        quelle=self.temp/'quelle.sqlite'
        con=sqlite3.connect(quelle);con.execute('PRAGMA journal_mode=WAL');con.execute('PRAGMA wal_autocheckpoint=0')
        con.execute('CREATE TABLE t(x)');con.executemany('INSERT INTO t VALUES (?)',[(i,) for i in range(500)]);con.commit()
        for endung in ['','-wal','-shm']:
            shutil.copy2(str(quelle)+endung,daten/('bibliotheken/konto/library.sqlite'+endung))
        con.close()
        backup=self.temp/'zustand';fern.sichere_zustand(daten,backup)
        fern.pruefe_datenbanken(backup,self.temp/'pruefung')
        self.assertEqual(fern.pruefe_zustand(daten,backup),3)
        self.assertFalse((self.temp/'pruefung').exists(),'die Arbeitskopie ist wieder weg')

    def test_defekte_sicherung_stoppt_vor_programmtausch(self):
        programm=self.temp/'app';programm.mkdir();(programm/'v').write_text('alt')
        daten=self.temp/'daten';daten.mkdir();backup=self.temp/'backup';backup.mkdir()
        fern.sichere(programm,backup/'programm');fern.sichere(daten,backup/'daten')
        (backup/'programm/v').write_text('anders')
        with self.assertRaises(ValueError):
            fern.tausche_mit_rueckweg(programm,self.temp/'neu',daten,backup,'probe',starte=lambda:self.fail('gestartet'),stoppe=lambda:None,gesund=lambda:True)
        self.assertEqual((programm/'v').read_text(),'alt')

    def test_linux_baut_ohne_originalrepo_zurueckzusetzen(self):
        script=release.linux_bau('pv-1.2.3-'+'a'*32,'b'*40)
        if os.name!='nt':  # Windows-Runner: „bash“ ist dort die WSL-Hülle ohne System
            subprocess.run(['bash','-n'],input=script,text=True,check=True)
        self.assertNotIn('reset',script);self.assertNotIn('git clean',script)
        self.assertIn('mktemp -d',script);self.assertIn('git clone',script)
        self.assertIn('checkout --quiet --detach '+'b'*40,script)
        self.assertNotIn('photo_vault',script)
        windows=release.WINDOWS_BAU.format(kennung='probe',flutter='test',commit='b'*40)
        self.assertNotIn('reset',windows);self.assertNotIn('git clean',windows)
        self.assertIn('PhotoVaultBuilds/probe',windows)

    def test_isolierter_baum_erhaelt_lokale_aenderungen_auch_bei_fehler(self):
        repo=self.temp/'original';repo.mkdir()
        def git(*args):return subprocess.check_output(['git',*args],cwd=repo,text=True).strip()
        git('init','-q');git('config','user.name','test');git('config','user.email','')
        (repo/'datei').write_text('commit');git('add','datei');git('commit','-qm','test')
        commit=git('rev-parse','HEAD');(repo/'datei').write_text('offene arbeit')
        with patch.object(release,'REPO',repo):
            with self.assertRaises(RuntimeError):
                with release.isolierter_baum(self.temp,commit) as kopie:
                    self.assertEqual((kopie/'datei').read_text(),'commit')
                    raise RuntimeError('Probeabbruch')
            self.assertEqual(release.REPO,repo)
        self.assertEqual((repo/'datei').read_text(),'offene arbeit')
        self.assertFalse(any(self.temp.glob('quelle-*')))

    def test_fehlendes_oder_veraendertes_paket_stoppt_vor_push(self):
        with patch('release.dateien',return_value=['a.zip']):
            (self.temp/'a.zip').write_bytes(b'ab')
            (self.temp/'SHA256SUMS.txt').write_text(hashlib.sha256(b'ab').hexdigest()+'  a.zip\n')
            (self.temp/'BUILD-STAND.json').write_text(json.dumps({'fassung':'1.2.3','commit':'a'*40,'pakete':{'a.zip':hashlib.sha256(b'ab').hexdigest()}}))
            with patch('release.lauf',return_value='a'*40):
                release.pruefe_releasepakete('1.2.3',self.temp)
            (self.temp/'a.zip').write_bytes(b'ac')
            with self.assertRaises(SystemExit):release.pruefe_releasepakete('1.2.3',self.temp)


class Rueckfallkopien(unittest.TestCase):
    """#585: Platz melden, Rückfallkopien je Kennung, Löschen nur gezielt."""
    def setUp(self):
        self.temp=Path(tempfile.mkdtemp(prefix='pv_kopien_'))
        self.addCleanup(release.entferne_baum,self.temp)
        self.sicherungen=self.temp/'backups';self.sicherungen.mkdir()
        self.opt=self.temp/'opt';self.opt.mkdir()
        self.programm=self.opt/'photo-vault-server';(self.programm/'bin').mkdir(parents=True)
        (self.programm/'bin/photo_vault_server').write_bytes(b'p'*10)
        self.daten=self.temp/'daten';(self.daten/'bibliotheken/konto/library/originals').mkdir(parents=True)
        (self.daten/'server.sqlite').write_bytes(b'd'*100)
        (self.daten/'bibliotheken/konto/library/originals/foto.jpg').write_bytes(b'f'*1000)
        self.k1,self.k2='1'*32,'2'*32
        from collections import namedtuple
        self.Nutzung=namedtuple('Nutzung','total used free')

    def _frei(self,frei):
        return patch('server_wartung_fern.shutil.disk_usage',return_value=self.Nutzung(10**12,0,frei))

    def _kopie(self,kennung,zeit,version=None,groesse=50,mit_programm=True):
        s=self.sicherungen/('photovault-'+kennung);(s/'programm').mkdir(parents=True)
        (s/'programm/bin').write_bytes(b's'*groesse)
        if version:(s/'geprueft.json').write_text(json.dumps({'version':version,'umfang':'zustand'}))
        os.utime(s,(zeit,zeit))
        if mit_programm:
            # Der alt-Ordner trägt das Datum seiner eigenen Installation, nicht das der Sicherung.
            a=self.opt/('photo-vault-server.alt-'+kennung);a.mkdir();(a/'bin').write_bytes(b'a'*groesse)
            os.utime(a,(zeit-100000,zeit-100000))

    def test_kopien_werden_je_kennung_gepaart_und_nach_sicherungszeit_sortiert(self):
        self._kopie(self.k2,2_000_000,'3.82.0')
        self._kopie(self.k1,1_000_000,'3.81.0',mit_programm=False)
        (self.opt/'photo-vault-server.alt-keine-kennung').mkdir()
        (self.sicherungen/'photovault-fremd').mkdir()
        if os.name!='nt':(self.sicherungen/('photovault-'+'3'*32)).symlink_to(self.sicherungen/('photovault-'+self.k2))
        kopien=fern.rueckfallkopien(self.sicherungen,self.programm)
        self.assertEqual([k['kennung'] for k in kopien],[self.k1,self.k2])
        geprueft=lambda v:len(json.dumps({'version':v,'umfang':'zustand'}))  # zählt zur Sicherung
        self.assertIsNone(kopien[0]['programm']);self.assertEqual(kopien[0]['version'],'3.81.0');self.assertEqual(kopien[0]['groesse'],50+geprueft('3.81.0'))
        self.assertEqual(kopien[1]['groesse'],100+geprueft('3.82.0'));self.assertTrue(kopien[1]['programm'].endswith('.alt-'+self.k2))
        self.assertEqual(kopien[1]['zeit'],2_000_000,'die Zeit der Sicherung, nicht die des alt-Ordners')

    def test_platzbedarf_waehlt_umfang_und_nennt_fehlbetrag(self):
        pfade=[self.sicherungen,self.daten.parent,self.opt]
        zusatz=100*6+fern.GB;voll,zustand=1110,110
        with self._frei(2*voll+zusatz):
            b=fern.platzbedarf(self.daten,self.programm,100,pfade)
        self.assertEqual((b['voll'],b['zustand'],b['zusatz'],b['umfang'],b['fehlt']),(voll,zustand,zusatz,'voll',0))
        self.assertEqual(set(b['orte']),{str(p) for p in pfade})
        with self._frei(2*voll+zusatz-1):
            self.assertEqual(fern.platzbedarf(self.daten,self.programm,100,pfade)['umfang'],'zustand')
        with self._frei(2*zustand+zusatz-7):
            b=fern.platzbedarf(self.daten,self.programm,100,pfade)
        self.assertIsNone(b['umfang']);self.assertEqual(b['fehlt'],7)

    def test_bestand_liest_nur_und_aufraeumen_loescht_nur_genannte_kennungen(self):
        self._kopie(self.k1,1_000_000,'3.81.0');self._kopie(self.k2,2_000_000,'3.82.0')
        with self._frei(10*fern.GB):
            stand=fern.bestand({'daten':str(self.daten),'paketgroesse':100},sicherungen=self.sicherungen,programm=self.programm)
        self.assertEqual(stand['bedarf']['umfang'],'voll');self.assertEqual([k['kennung'] for k in stand['kopien']],[self.k1,self.k2])
        self.assertTrue((self.sicherungen/('photovault-'+self.k1)).exists(),'bestand ändert nichts')
        for schlecht in [['nicht-hex'],['3'*32],[],[self.k2,'x'],[self.k2,'3'*32]]:
            with self.assertRaises(ValueError):
                fern.aufraeumen({'daten':str(self.daten),'kennungen':schlecht},sicherungen=self.sicherungen,programm=self.programm)
        self.assertTrue((self.sicherungen/('photovault-'+self.k2)).exists(),'eine ungültige Liste löscht auch ihre gültigen Einträge nicht')
        with self._frei(10*fern.GB):
            ergebnis=fern.aufraeumen({'daten':str(self.daten),'kennungen':[self.k1]},sicherungen=self.sicherungen,programm=self.programm)
        self.assertEqual(sorted(ergebnis['geloescht']),sorted([str(self.sicherungen/('photovault-'+self.k1)),str(self.opt/('photo-vault-server.alt-'+self.k1))]))
        self.assertEqual([k['kennung'] for k in ergebnis['kopien']],[self.k2])
        self.assertTrue(self.programm.exists());self.assertTrue((self.daten/'server.sqlite').exists())

    def test_fernmodul_verteilt_nach_aktion(self):
        with self.assertRaises(ValueError):fern.main({'aktion':'loeschen-alles'})
        with patch.object(fern,'aufraeumen',return_value={'geloescht':[]}) as weg,patch('sys.stdout',new_callable=io.StringIO) as out:
            fern.main({'aktion':'aufraeumen','daten':'/d','kennungen':[]})
        weg.assert_called_once();self.assertEqual(json.loads(out.getvalue()),{'geloescht':[]})
        with patch.object(fern,'aktualisiere') as update:
            fern.main({'kennung':'x'})
        update.assert_called_once_with({'kennung':'x'})


class Platzmeldung(unittest.TestCase):
    """#585: Bericht vor dem Update; Löschen nur nach Auswahl und „ja“."""
    GB=1024**3
    def setUp(self):
        self.temp=Path(tempfile.mkdtemp(prefix='pv_platz_'))
        self.addCleanup(release.entferne_baum,self.temp)
        self.paket=self.temp/'paket.tar.gz';self.paket.write_bytes(b'p'*100)
        self.kopien=[{'kennung':'a'*32,'sicherung':'/var/backups/photovault-a','programm':'/opt/photo-vault-server.alt-a',
                      'groesse':int(0.9*self.GB),'zeit':1765180680,'version':'3.81.0','umfang':'zustand'},
                     {'kennung':'b'*32,'sicherung':'/var/backups/photovault-b','programm':None,
                      'groesse':int(0.6*self.GB),'zeit':1765380360,'version':None,'umfang':None}]

    def _stand(self,kopien=None,umfang='zustand',frei=8*1024**3):
        orte={o:{'frei':frei,'gesamt':16*self.GB} for o in ['/var/backups','/var/lib','/opt']}
        return {'bedarf':{'orte':orte,'voll':100*self.GB,'zustand':int(0.6*self.GB),'zusatz':int(1.1*self.GB),
                          'umfang':umfang,'fehlt':0 if umfang else int(1.5*self.GB)},
                'kopien':self.kopien if kopien is None else kopien}

    def test_bericht_nennt_platz_bedarf_und_kopien(self):
        zeilen=server_wartung.bericht(self._stand())
        self.assertEqual(zeilen[0],'Frei an /var/backups, /var/lib, /opt: 8,0 GB von 16,0 GB.')
        self.assertIn('Vollsicherung 100,0 GB, nötig 201,1 GB: passt nicht',zeilen[1])
        self.assertIn('Zustandssicherung 0,6 GB, nötig 2,3 GB: passt.',zeilen[1])
        self.assertEqual(zeilen[2],'Rückfallkopien auf dem Server (2, zusammen 1,5 GB):')
        self.assertIn('aaaaaaaa…',zeilen[3]);self.assertIn('vor dem Update auf 3.81.0',zeilen[3]);self.assertNotIn('[',zeilen[3])
        self.assertIn('Fassung unbekannt  [nur Sicherung, jüngste, aktueller Rückweg]',zeilen[4])
        self.assertIn('es fehlen 1,5 GB',server_wartung.bericht(self._stand(umfang=None))[1])
        self.assertEqual(server_wartung.bericht(self._stand(kopien=[]))[2],'Keine Rückfallkopien auf dem Server.')

    def test_auswahl_versteht_nummern_alte_und_leer(self):
        self.assertEqual(server_wartung.auswahl('',3),[])
        self.assertEqual(server_wartung.auswahl('alte',3),[1,2])
        self.assertEqual(server_wartung.auswahl(' 1, 3 ',3),[1,3])
        for falsch in ['0','4','x','1 1','alle']:
            self.assertIsNone(server_wartung.auswahl(falsch,3),falsch)

    def test_geloescht_wird_nur_nach_auswahl_und_ja(self):
        faelle=[([''],None),(['alte','nein'],None),(['quatsch'],None),(['alte','ja'],['a'*32]),(['2','JA'],['b'*32]),(['1 2','ja'],['a'*32,'b'*32])]
        for antworten,erwartet in faelle:
            aufrufe=[];eingaben=iter(antworten);ausgaben=[]
            def fern(ziele,args):
                aufrufe.append(args)
                if args['aktion']=='bestand':return self._stand()
                return {'geloescht':['/var/backups/photovault-x'],'kopien':[],'orte':self._stand()['bedarf']['orte']}
            with patch('server_wartung.fern',side_effect=fern):
                stand=server_wartung.vorbereiten({'server_daten':'/srv/daten'},self.paket,eingabe=lambda _:next(eingaben),ausgabe=ausgaben.append)
            geloescht=[a['kennungen'] for a in aufrufe if a['aktion']=='aufraeumen']
            self.assertEqual(geloescht,[erwartet] if erwartet else [],antworten)
            self.assertEqual(aufrufe[0]['paketgroesse'],100);self.assertEqual(stand['bedarf']['umfang'],'zustand')
            self.assertEqual(len([a for a in aufrufe if a['aktion']=='bestand']),2 if erwartet else 1,'nach dem Löschen wird der Stand neu gelesen')
            if antworten==['quatsch']:self.assertIn('Eingabe nicht verstanden; nichts gelöscht.',ausgaben)

    def test_nachbericht_nennt_neue_kopie_und_platz(self):
        vorher=self._stand()
        nachher=self._stand(kopien=self.kopien+[{'kennung':'c'*32,'sicherung':'/var/backups/photovault-c','programm':'/opt/x.alt-c',
                                                 'groesse':int(0.9*self.GB),'zeit':1765400000,'version':'3.83.0','umfang':'zustand'}],frei=7*1024**3)
        ausgaben=[]
        with patch('server_wartung.fern',return_value=nachher):
            server_wartung.nachbericht({'server_daten':'/srv/daten'},self.paket,vorher,ausgabe=ausgaben.append)
        self.assertEqual(ausgaben[0],'Frei an /var/backups, /var/lib, /opt: 7,0 GB von 16,0 GB.')
        self.assertEqual(ausgaben[1],'Neue Rückfallkopie cccccccc… (0,9 GB, zustand); insgesamt 3 Rückfallkopien, 2,4 GB.')

    def test_ohne_datenordner_kein_serverkontakt(self):
        with patch('server_wartung.subprocess.run') as run:
            with self.assertRaises(SystemExit):server_wartung.bestand({},self.paket)
            with self.assertRaises(SystemExit):server_wartung.aufraeumen({'server_daten':'/'},['a'*32])
        run.assert_not_called()
