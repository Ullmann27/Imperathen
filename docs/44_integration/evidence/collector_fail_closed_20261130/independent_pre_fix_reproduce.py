import contextlib, copy, hashlib, importlib.util, io, json, os, pathlib, subprocess, sys, tempfile, zipfile
from unittest import mock
repo=pathlib.Path('/tmp/imperathen-governance-controls-20261130')
sys.path[:0]=[str(repo/'tools'),str(repo/'tools/tests')]
import test_collect_github_dual_platform_proof as testmod
import collect_github_dual_platform_proof as c
import verify_dual_platform_provenance as g

def zipped(files):
    b=io.BytesIO()
    with zipfile.ZipFile(b,'w') as z:
        for name,payload in files.items(): z.writestr(name,payload)
    return b.getvalue()

case=testmod.ImperathenCollectorTests();case.setUp()
try:
    fake_engine=case.root/'fake-engine';fake_engine.write_bytes(b'synthetic-no-execution-engine')
    case.policy['engine']['binary_sha256']=g.file_sha256(fake_engine)
    inv=[{'path':'prototype/assets/fixture','mode':'100644','git_blob':'1'*40,'bytes':4,'sha256':'2'*64},
         {'path':'quality/fixture.json','mode':'100644','git_blob':'3'*40,'bytes':5,'sha256':'4'*64}]
    case.source.update(files_sha256=g.object_sha256(inv),resources_sha256=g.object_sha256(inv[:1]),dependencies_sha256=g.object_sha256(inv[1:]))
    (case.root/'ci').mkdir()
    (case.root/'ci/dual-platform-policy.json').write_text(json.dumps(case.policy))
    (case.root/'ci/github-proof-plan.json').write_text(json.dumps(case.plan))
    jobs=[{'name':name,'id':idx,'run_id':123,'head_sha':case.source['commit'],'status':'completed','conclusion':'success',
           'started_at':'2026-11-30T01:00:00Z','completed_at':'2026-11-30T02:00:00Z',
           'steps':[{'name':s,'status':'completed','conclusion':'success'} for s in steps]}
          for idx,(name,steps) in enumerate(c.REQUIRED_STEPS.items(),1)]
    jobs.append({'name':'imperathen-dual-proof-collector','id':3,'run_id':123,'head_sha':case.source['commit']})
    run={'id':123,'head_sha':case.source['commit'],'repository':{'full_name':c.REPOSITORY},'run_number':42,'path':c.WORKFLOW,'run_attempt':1}
    apk_files={str(p.relative_to(case.apk_root)):p.read_bytes() for p in case.apk_root.rglob('*') if p.is_file()}
    gate_files={str(p.relative_to(case.evidence)):p.read_bytes() for p in case.evidence.rglob('*') if p.is_file()}
    visual_files={'source-commit.txt':case.source['commit']+'\n'}
    payloads={c.APK_ARTIFACT.replace('{run_number}','42'):zipped(apk_files),
              c.GATE_ARTIFACT.replace('{run_number}','42'):zipped(gate_files),
              c.VISUAL_ARTIFACT.replace('{run_number}','42'):zipped(visual_files)}
    metadata={name:{'id':100+i,'name':name,'created_at':'2026-11-30T01:30:00Z','digest':'sha256:'+hashlib.sha256(data).hexdigest()} for i,(name,data) in enumerate(payloads.items())}
    def download(policy,meta,target):
        data=payloads[meta['name']];assert 'sha256:'+hashlib.sha256(data).hexdigest()==meta['digest'];target.write_bytes(data)
    def verify(command,**kwargs):
        if command[0]=='/synthetic/apksigner':return subprocess.CompletedProcess(command,0,'Signer #1 certificate SHA-256 digest: '+'c'*64)
        if command[0]=='/synthetic/aapt2':return subprocess.CompletedProcess(command,0,"package: name='at.heinz.imperathen' versionCode='1'\nnative-code: 'arm64-v8a'\n")
        raise AssertionError('Unexpected subprocess '+repr(command))
    with contextlib.ExitStack() as stack:
        stack.enter_context(mock.patch.dict(os.environ,{'GITHUB_RUN_ID':'123','GITHUB_REPOSITORY':c.REPOSITORY,'GITHUB_SHA':case.source['commit'],'GITHUB_RUN_NUMBER':'42','GITHUB_RUN_ATTEMPT':'1','APKSIGNER':'/synthetic/apksigner','AAPT2':'/synthetic/aapt2'}))
        stack.enter_context(mock.patch.object(c.gate,'collect_source',return_value=(case.source,inv)))
        stack.enter_context(mock.patch.object(c.gate,'api_get',return_value=run))
        stack.enter_context(mock.patch.object(c,'pages',return_value=jobs))
        stack.enter_context(mock.patch.object(c.shutil,'which',return_value=str(fake_engine)))
        stack.enter_context(mock.patch.object(c.subprocess,'check_output',return_value='4.7.2.stable.synthetic\n'))
        stack.enter_context(mock.patch.object(c.subprocess,'run',side_effect=verify))
        stack.enter_context(mock.patch.object(c,'github_artifact',side_effect=lambda policy,rid,sha,name: metadata[name]))
        stack.enter_context(mock.patch.object(c,'download_github_artifact',side_effect=download))
        record=c.collect(case.root,case.root/'proof')
    visual_result={'negative_control':'Visual archive contains source-commit.txt only, zero PNGs/reports/logs','accepted':record['validation']['status']=='passed','visual_entries':list(visual_files),'actual_network_downloads':0,'actual_engine_executions':0,'actual_signature_verifications':0,'scope':'Synthetic collector/control-flow test, never APK or product acceptance'}
    first_fingerprint=case.motion['source_fingerprint']
    case.motion['source_fingerprint']='e'*64
    case.engine['motion_source_fingerprint']='e'*64
    case.build['motion_source_fingerprint']='e'*64
    case.write_inputs()
    _,second_binding=case.bind()
    second=copy.deepcopy(record);second['imperathen_build_binding']=second_binding
    second['environment'].update(provider='gitlab',project_id='89577832',run_id='456',job_id='7',url='https://gitlab.com/Ullmann27/Imperathen/-/pipelines/456',started_at='2026-12-01T12:00:00+00:00',finished_at='2026-12-01T13:00:00+00:00')
    # Both exact build/motion/engine bindings are accepted independently.
    assert record['imperathen_build_binding']['motion_gate_sha256'] != second_binding['motion_gate_sha256']
    paired=g.validate_pair(record,second,case.policy)
    pair_result={'negative_control':'Same tracked source inventory; two actual binder calls accept internally consistent but distinct build/motion/engine source fingerprints','accepted_by_pair':paired['status']=='passed','github_input_fingerprint':first_fingerprint,'gitlab_input_fingerprint':case.motion['source_fingerprint'],'both_binder_calls_accepted':True,'current_collector_emits_original_motion_fingerprint': 'motion_source_fingerprint' in record['imperathen_build_binding'],'scope':'Synthetic pair comparison only; no claim of valid real GitLab proof or provider acceptance'}
    result={'collector_commit':'424236126a82324ab2401adfe03c90a24f998034','collector_sha256':g.file_sha256(repo/'tools/collect_github_dual_platform_proof.py'),'checks':[visual_result,pair_result]}
    out=pathlib.Path('/tmp/imperathen-collector-review/review.json');out.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
finally:case.doCleanups()
