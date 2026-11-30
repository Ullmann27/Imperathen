import copy,hashlib,json,pathlib,sys
from unittest import mock
repo=pathlib.Path('/tmp/imperathen-governance-controls-20261130')
sys.path[:0]=[str(repo/'tools'),str(repo/'tools/tests')]
import test_collect_github_dual_platform_proof as t
import collect_github_dual_platform_proof as c
import verify_dual_platform_provenance as g
case=t.ImperathenCollectorTests();case.setUp();results=[]
try:
 (case.root/'ci').mkdir()
 (case.root/'ci/dual-platform-policy.json').write_text(json.dumps(case.policy))
 (case.root/'ci/github-proof-plan.json').write_text(json.dumps(case.plan))
 with mock.patch.object(c.gate,'collect_source') as source, mock.patch.object(c.gate,'api_get') as api, mock.patch.object(c,'download_github_artifact') as download:
  try:c.collect(case.root,case.root/'blocked-output');raise AssertionError('collector unexpectedly produced proof')
  except g.GateError as e:
   assert 'TECHNICAL BLOCKER' in str(e);results.append({'control':'visual collection blocked before source/API/download/output','blocked':True,'reason':str(e)})
  source.assert_not_called();api.assert_not_called();download.assert_not_called();assert not (case.root/'blocked-output').exists()
 _,first=case.bind()
 case.motion['source_fingerprint']='e'*64;case.engine['motion_source_fingerprint']='e'*64;case.build['motion_source_fingerprint']='e'*64;case.write_inputs();_,second=case.bind()
 a={'source':case.source,'imperathen_build_binding':first,'validation':{'plan_sha256':g.object_sha256(case.policy)},'environment':{'finished_at':'2026-11-30T01:00:00Z','url':'https://github.com/Ullmann27/Imperathen/actions/runs/1'},'artifacts':[]}
 b=copy.deepcopy(a);b['environment']={'started_at':'2026-11-30T02:00:00Z','url':'https://gitlab.com/Ullmann27/Imperathen/-/pipelines/2'}
 assert g.validate_pair(a,b,case.policy)['status']=='passed'
 results.append({'control':'matching actual binder input fingerprints remain accepted by pair','accepted':True})
 b['imperathen_build_binding']=second
 try:g.validate_pair(a,b,case.policy);raise AssertionError('mismatched production input accepted')
 except g.GateError as e:
  assert 'different materialized' in str(e);results.append({'control':'two different internally valid binder fingerprints are rejected by pair','blocked':True,'reason':str(e)})
 del b['imperathen_build_binding']
 try:g.validate_pair(a,b,case.policy);raise AssertionError('missing materialized binding accepted')
 except g.GateError as e:
  assert 'binding is missing' in str(e);results.append({'control':'missing materialized producer binding is rejected','blocked':True})
 result={'commit_under_review':'6519795711368085deba1b745058bb76e80572c2','collector_sha256':hashlib.sha256((repo/'tools/collect_github_dual_platform_proof.py').read_bytes()).hexdigest(),'gate_sha256':hashlib.sha256((repo/'tools/verify_dual_platform_provenance.py').read_bytes()).hexdigest(),'controls':results,'scope':'Synthetic fail-closed and binder/pair tests only; no engine, APK, signature, provider acceptance or external network execution','repository_sources_changed':False}
 out=pathlib.Path('/tmp/imperathen-collector-review/postfix_review.json');out.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
finally:case.doCleanups()
