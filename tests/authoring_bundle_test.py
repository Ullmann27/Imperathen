"""Synthetic end-to-end overlay and failure-path tests; no provider/runtime acceptance."""
import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zipfile
import stat
from unittest.mock import patch

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools/integration'))
from authoring_review import inventory, sha
from authoring_candidates_test import bvh_fixture, ROLES
from authoring_bundle import BAND,GAIT,VOICE,assemble,write_overlay,zip_packages,voice_index,voice_status,clean_path,local_file,bytes_json


class BundleTest(unittest.TestCase):
    def setUp(self):
        temp=tempfile.TemporaryDirectory();self.addCleanup(temp.cleanup)
        self.root=Path(temp.name);self.checkout=self.root/'checkout';self.inputs=self.root/'inputs';self.inputs.mkdir();self.dest=self.root/'result'
        self.band=self.checkout/BAND;self.band.mkdir(parents=True)
        self.doc={'schema_version':1,'mission':'I-01','steps':[{'id':'one','npc':'julia','text':'Alt eins','carried':{'add':['coin']}},{'id':'two','npc':'julia','text':'Alt zwei'}], 'slice':{'steps':{'three':{'npc':'julia','text':'Alt drei','options':[{'id':'yes','label':'Ja'}]}}}}
        self.put(self.band/'index.json',{'schema_version':1,'order':['I-01']});self.put(self.band/'I-01.json',self.doc)
        self.put(self.checkout/VOICE,{'lines':[]})
        sample={'pelvis':[0,0,0,1],'spine':[0,0,0,1],**{k:[0,-1,0] for k in ('upper_L','lower_L','upper_R','lower_R')}}
        self.baseline={'schema':1,'source_credit':'synthetic','source_archive_sha256':'test','source_url':'test','clips':{'march':{'stance_fraction':.53,'stride_per_leg':1.8,'samples':[sample]*3},'run':{'stance_fraction':.32,'stride_per_leg':3.2,'samples':[sample]*3}}}
        self.put(self.checkout/GAIT,self.baseline)
        self.pkg1=bytes_json({'Objects':[{'Id':'0x01','Speaker':'0xAA','Text':'Neu eins'}]});self.pkg2=bytes_json({'Objects':[{'Id':'0x02','Speaker':'0xAA','Text':'Neu zwei'}]})
        inv=inventory(self.band)
        def mapping(raw,source,target,old):
            return {'source_sha256':sha(raw),'save_order_sha256':inv['save_order_sha256'],'target_files_sha256':inv['files_sha256'],'bindings':[{'object_pointer':'/Objects/0','id_pointer':'/Id','speaker_pointer':'/Speaker','text_pointer':'/Text','source_id':source,'source_speaker_id':'0xAA','target':target,'target_npc':'julia','old_text_sha256':sha(old.encode())}]}
        self.map1=mapping(self.pkg1,'0x01','I-01/step/one','Alt eins');self.map2=mapping(self.pkg2,'0x02','I-01/step/two','Alt zwei')
        self.put(self.inputs/'map1.json',self.map1);self.put(self.inputs/'map2.json',self.map2)
        self.manifest={'schema':'imperathen.authoring-bundle/v1','story':{'archive':'export.zip','archive_sha256':'','packages':[{'member':'a.json','mapping':'map1.json'},{'member':'b.json','mapping':'map2.json'}]}}
        self.archive()
    def put(self,path,obj):
        path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(bytes_json(obj))
    def archive(self,extra=()):
        p=self.inputs/'export.zip'
        with zipfile.ZipFile(p,'w') as z:
            z.writestr('a.json',self.pkg1);z.writestr('b.json',self.pkg2)
            for k,v in extra:z.writestr(k,v)
        self.manifest['story']['archive_sha256']=sha(p.read_bytes())
    def build(self):return assemble(self.checkout,self.inputs,self.manifest)
    def motion(self,action='march'):
        raw=bvh_fixture();(self.inputs/(action+'.bvh')).write_bytes(raw)
        self.put(self.inputs/(action+'.json'),{'source_sha256':sha(raw),'baseline_sha256':sha((self.checkout/GAIT).read_bytes()),'up_axis':'Y','meters_per_unit':.01,'start_frame':0,'end_frame':60,'clip':action,'bones':{r:r for r in ROLES}})
        return {'source':action+'.bvh','mapping':action+'.json'}
    def voice(self,text='Neu eins',speaker='julia',lid='test1'):
        key=sha(text.encode())[:16];line={'line_id':lid,'speaker_id':speaker,'text':text,'text_key':key,'file':'lines/'+lid+'.ogg','visemes':'visemes/'+lid+'.json'}
        folder=self.checkout/VOICE;folder=folder.parent
        p=folder/line['file'];p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(b'fixture only')
        self.put(folder/line['visemes'],{'schema_version':1,'line_id':lid,'speaker_id':speaker,'text_key':key});return line
    def test_merge_two_packages(self):
        out,r=self.build();d=json.loads(out[BAND+'/I-01.json']);self.assertEqual([x['text'] for x in d['steps']],['Neu eins','Neu zwei']);self.assertEqual(d['steps'][0]['carried'],self.doc['steps'][0]['carried']);self.assertEqual(d['slice'],self.doc['slice']);self.assertEqual(len(r['inputs']['dialogues']),2)
    def test_source_missions_unchanged(self):
        old=(self.band/'I-01.json').read_bytes();self.build();self.assertEqual(old,(self.band/'I-01.json').read_bytes())
    def test_save_order_hash(self):self.assertEqual(self.build()[1]['inputs']['save_order_sha256'],inventory(self.band)['save_order_sha256'])
    def test_index_never_in_overlay(self):self.assertNotIn(BAND+'/index.json',self.build()[0])
    def test_voice_missing(self):self.assertEqual(self.build()[1]['inputs']['dialogues'][0]['voice']['status'],'missing_or_ambiguous_exact_voice')
    def test_voice_exact_assets(self):
        self.put(self.checkout/VOICE,{'lines':[self.voice()]});r=self.build()[1];self.assertEqual(r['inputs']['dialogues'][0]['voice']['status'],'exact_manifest_and_assets_present_not_acoustically_verified');self.assertFalse(r['audio_review_passed'])
    def test_voice_wrong_speaker(self):
        self.put(self.checkout/VOICE,{'lines':[self.voice(speaker='marcus')]});self.assertEqual(self.build()[1]['inputs']['dialogues'][0]['voice']['status'],'missing_or_ambiguous_exact_voice')
    def test_voice_duplicate_id(self):
        line=self.voice();self.put(self.checkout/VOICE,{'lines':[line,dict(line,kind='combat')]});self.assertEqual(self.build()[1]['inputs']['dialogues'][0]['voice']['status'],'missing_or_ambiguous_exact_voice')
    def test_voice_duplicate_text(self):
        self.put(self.checkout/VOICE,{'lines':[self.voice(),self.voice(lid='test2')]});self.assertEqual(self.build()[1]['inputs']['dialogues'][0]['voice']['status'],'missing_or_ambiguous_exact_voice')
    def test_voice_bad_viseme_identity(self):
        line=self.voice();self.put((self.checkout/VOICE).parent/line['visemes'],{'schema_version':1,'line_id':'wrong'});self.put(self.checkout/VOICE,{'lines':[line]});self.assertEqual(self.build()[1]['inputs']['dialogues'][0]['voice']['status'],'missing_or_unsafe_audio_or_visemes')
    def test_voice_unsafe_path(self):
        line=self.voice();line['file']='../outside';self.put(self.checkout/VOICE,{'lines':[line]});self.assertEqual(self.build()[1]['inputs']['dialogues'][0]['voice']['status'],'missing_or_unsafe_audio_or_visemes')
    def test_wrong_archive_hash(self):
        self.manifest['story']['archive_sha256']='0'*64
        with self.assertRaisesRegex(ValueError,'Wrong export ZIP hash'):self.build()
    def test_wrong_member_hash(self):
        self.map1['source_sha256']='0'*64;self.put(self.inputs/'map1.json',self.map1)
        with self.assertRaisesRegex(ValueError,'Wrong articy package'):self.build()
    def test_import_source_archive_rejected_even_when_fdx_not_selected(self):
        self.archive([('original.fdx',b'<FinalDraft/>')])
        self.assertRaisesRegex(ValueError,'not an articy Generic Engine export',self.build)
    def test_import_source_json_cannot_become_dialogue_candidate(self):
        self.pkg1=bytes_json({'schema':'imperathen.author_source_articy_staging/v1','Objects':[{'Id':'0x01','Speaker':'0xAA','Text':'Neu eins'}]})
        self.map1['source_sha256']=sha(self.pkg1);self.put(self.inputs/'map1.json',self.map1);self.archive()
        self.assertRaisesRegex(ValueError,'not an articy Generic Engine export',self.build)
    def test_missing_package(self):
        self.manifest['story']['packages'][0]['member']='missing.json'
        with self.assertRaisesRegex(ValueError,'package missing'):self.build()
    def test_duplicate_package(self):
        self.manifest['story']['packages'].append(self.manifest['story']['packages'][0])
        with self.assertRaisesRegex(ValueError,'Duplicate package'):self.build()
    def test_duplicate_cross_package_target(self):
        self.map2['bindings'][0].update(target='I-01/step/one',old_text_sha256=sha(b'Alt eins'));self.put(self.inputs/'map2.json',self.map2)
        with self.assertRaisesRegex(ValueError,'Duplicate cross-package'):self.build()
    def test_duplicate_cross_package_id(self):
        self.pkg2=bytes_json({'Objects':[{'Id':'0x01','Speaker':'0xAA','Text':'Neu zwei'}]});self.map2['source_sha256']=sha(self.pkg2);self.map2['bindings'][0]['source_id']='0x01';self.put(self.inputs/'map2.json',self.map2);self.archive()
        with self.assertRaisesRegex(ValueError,'Duplicate cross-package'):self.build()
    def test_conflicting_cross_package_speaker(self):
        self.pkg2=bytes_json({'Objects':[{'Id':'0x02','Speaker':'0xBB','Text':'Neu zwei'}]});self.map2['source_sha256']=sha(self.pkg2);self.map2['bindings'][0]['source_speaker_id']='0xBB';self.put(self.inputs/'map2.json',self.map2);self.archive()
        with self.assertRaisesRegex(ValueError,'Conflicting cross-package'):self.build()
    def test_archive_path_traversal(self):
        self.archive([('../bad.txt',b'x')]);self.assertRaisesRegex(ValueError,'Unsafe relative path',self.build)
    def test_archive_case_collision(self):
        self.archive([('A.JSON',b'x')]);self.assertRaisesRegex(ValueError,'Duplicate archive path',self.build)
    def test_archive_symlink(self):
        i=zipfile.ZipInfo('link');i.create_system=3;i.external_attr=(stat.S_IFLNK|0o777)<<16;self.archive([(i,b'outside')]);self.assertRaisesRegex(ValueError,'Unsafe archive entry',self.build)
    def test_mapping_path_traversal(self):
        self.manifest['story']['packages'][0]['mapping']='../map.json';self.assertRaisesRegex(ValueError,'Unsafe relative path',self.build)
    def test_mapping_symlink(self):
        (self.inputs/'link.json').symlink_to(self.inputs/'map1.json');self.manifest['story']['packages'][0]['mapping']='link.json';self.assertRaisesRegex(ValueError,'Unsafe input path',self.build)
    def test_combined_story_and_motion(self):
        self.manifest['motions']=[self.motion()];out,r=self.build();self.assertIn(GAIT,out);self.assertEqual(len(json.loads(out[GAIT])['clips']['march']['samples']),61);self.assertIn(BAND+'/I-01.json',out);self.assertFalse(r['runtime_approved'])
    def test_motion_only_preserves_other_clip(self):
        self.manifest.pop('story');self.manifest['motions']=[self.motion()];out,r=self.build();self.assertEqual(json.loads(out[GAIT])['clips']['run'],self.baseline['clips']['run']);self.assertEqual(set(out),{GAIT})
    def test_two_gaits(self):
        self.manifest.pop('story');self.manifest['motions']=[self.motion('march'),self.motion('run')];out,r=self.build();self.assertEqual({x['clip'] for x in r['inputs']['motions']},{'march','run'});self.assertEqual(len(json.loads(out[GAIT])['clips']['run']['samples']),61)
    def test_duplicate_gait_rejected(self):
        a=self.motion();self.manifest['motions']=[a,a];self.assertRaisesRegex(ValueError,'Duplicate gait',self.build)
    def test_baseline_changed(self):
        self.manifest['motions']=[self.motion()];d=copy.deepcopy(self.baseline);d['source_credit']='changed';self.put(self.checkout/GAIT,d);self.assertRaisesRegex(ValueError,'Wrong baseline gait bytes',self.build)
    def test_write_and_readback(self):
        out,r=self.build();write_overlay(self.checkout,self.dest,out,r);self.assertEqual((self.dest/'overlay'/BAND/'I-01.json').read_bytes(),out[BAND+'/I-01.json']);self.assertEqual(json.loads((self.dest/'receipt.json').read_bytes()),r)
    def test_no_overwrite(self):
        out,r=self.build();self.dest.mkdir();p=self.dest/'keep';p.write_text('keep');self.assertRaisesRegex(ValueError,'already exists',write_overlay,self.checkout,self.dest,out,r);self.assertEqual(p.read_text(),'keep')
    def test_no_live_checkout(self):
        out,r=self.build();self.assertRaisesRegex(ValueError,'outside live checkout',write_overlay,self.checkout,self.checkout/'staging',out,r)
    def test_overlay_tamper(self):
        out,r=self.build();out[BAND+'/I-01.json']+=b' ';self.assertRaisesRegex(ValueError,'hash mismatch',write_overlay,self.checkout,self.dest,out,r);self.assertFalse(self.dest.exists())
    def test_no_approvals_fabricated(self):
        r=self.build()[1];self.assertTrue(all(r[k] is False for k in ('provider_provenance_verified','audio_review_passed','motion_review_passed','runtime_approved','apk_approved','live_checkout_modified')))
    def test_mapping_bytes_bound_to_receipt(self):
        self.manifest['motions']=[self.motion()];_,r=self.build();self.assertEqual(r['inputs']['dialogues'][0]['mapping_sha256'],sha((self.inputs/'map1.json').read_bytes()));self.assertEqual(r['inputs']['motions'][0]['mapping_sha256'],sha((self.inputs/'march.json').read_bytes()))
    def test_selected_package_budget(self):
        with patch('authoring_bundle.MAX_SELECTED',10):self.assertRaisesRegex(ValueError,'Selected JSON packages too large',self.build)
    def test_checkout_symlink_rejected(self):
        p=self.checkout/GAIT;copy_path=self.root/'gaits.json';p.rename(copy_path);p.symlink_to(copy_path);self.manifest['motions']=[self.motion()]
        self.assertRaisesRegex(ValueError,'Unsafe input path',self.build)
    def test_voice_wrong_track_type(self):
        line=self.voice();self.put((self.checkout/VOICE).parent/line['visemes'],['not a track']);self.put(self.checkout/VOICE,{'lines':[line]});self.assertEqual(self.build()[1]['inputs']['dialogues'][0]['voice']['status'],'missing_or_unsafe_audio_or_visemes')
    def test_changed_checkout_before_write(self):
        out,r=self.build();self.doc['steps'][0]['text']='Else';self.put(self.band/'I-01.json',self.doc);self.assertRaisesRegex(ValueError,'Checkout changed before staging',write_overlay,self.checkout,self.dest,out,r);self.assertFalse(self.dest.exists())
    def test_forged_approval_rejected(self):
        out,r=self.build();r['runtime_approved']=True;self.assertRaisesRegex(ValueError,'cannot carry approval',write_overlay,self.checkout,self.dest,out,r)
    def test_no_inputs(self):
        self.manifest.pop('story');self.assertRaisesRegex(ValueError,'No authoring inputs',self.build)
    def test_cli(self):
        self.put(self.inputs/'bundle.json',self.manifest);script=Path(__file__).resolve().parents[1]/'tools/integration/authoring_bundle.py';cmd=[sys.executable,str(script),'--checkout',str(self.checkout),'--manifest',str(self.inputs/'bundle.json'),'--destination',str(self.dest)];a=subprocess.run(cmd,capture_output=True,text=True);self.assertEqual(a.returncode,0,a.stderr);self.assertIn('review only',a.stdout);self.assertEqual(subprocess.run(cmd,capture_output=True).returncode,2)


if __name__=='__main__':unittest.main()
