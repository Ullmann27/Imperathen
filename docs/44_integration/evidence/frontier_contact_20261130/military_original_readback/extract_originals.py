import urllib.request,pathlib,hashlib,zipfile,json
base=pathlib.Path('/tmp/imperathen-frontier-work');dest=base/'original-R.zip'
url='https://d2ol7oe51mr4n9.cloudfront.net/user_3JBiq3Q9vttoZVrKhdbYLuTHXre/97e83c39-a813-47f0-be10-7275d94464de.zip'
wanted=[{"family":"unit_legacy_gladiator","lod":0,"sha256":"85dc66b0f0162955d8d17e90f6c8722697e10bca1fa7495eaf27d5f09cb47123"},{"family":"unit_legacy_gladiator","lod":1,"sha256":"f2ade0ca0ef8732022fe38165dd4392c769ceab6101d2afcc1726f1dcdac5d8b"},{"family":"unit_legacy_gladiator","lod":2,"sha256":"92686b8cc50f0d98f53052ef72363dfb23ab9f7bcb8b95861ce366d9b6a712ae"},{"family":"unit_legacy_gladiator","lod":3,"sha256":"94b080281e00e07fa2ed0c0a695aaed3c49e4f78d4e9532540e1c5e6d5f650fb"},{"family":"unit_legacy_mail_soldier","lod":0,"sha256":"08c2a0c4da2d5e07442290f29a2153057cf45edc61fc462faf63085ac8ad8543"},{"family":"unit_legacy_mail_soldier","lod":1,"sha256":"4ba5fc09681e12a3ec891e34288fa3c082c3b786f8943f4200d3696d3dab0a82"},{"family":"unit_legacy_mail_soldier","lod":2,"sha256":"0dc844d049cc272a54a41ad2be4cf24c6d70d490cb131c3dfc7045e92d37ab18"},{"family":"unit_legacy_mail_soldier","lod":3,"sha256":"c66720ad8f4abceca95a9dcc59d451f28570b2f7013410281ea3d7d7ba135d51"},{"family":"unit_legacy_roman_legionary_segmentata","lod":0,"sha256":"5abe84a09fe50b63c599b6236ccb0304800700e0b7c6baf1b10614424f363510"},{"family":"unit_legacy_roman_legionary_segmentata","lod":1,"sha256":"850476a5f83bcade108ef6400dc94201325846257ce3ebf61d12180b5c75685f"},{"family":"unit_legacy_roman_legionary_segmentata","lod":2,"sha256":"1c786533f698d8ff2f8767dc1b478b88d341a8e2686c0010f691e9e56f6d7cba"},{"family":"unit_legacy_roman_legionary_segmentata","lod":3,"sha256":"c0e57b979402cde4f066399981050210dd132577d5d6226bd0a5b92e07d35298"}]
sha='ba0d6877c7382b4eeb51d784360c49724452d5b644a2a9636e9702f22996fc72'
if not dest.exists():
 with urllib.request.urlopen(url,timeout=45) as src,dest.open('wb') as out:
  size=0
  while chunk:=src.read(1024*1024):
   size+=len(chunk)
   if size>42565639: raise RuntimeError('archive exceeded pinned size')
   out.write(chunk)
raw_sha=hashlib.sha256(dest.read_bytes()).hexdigest()
assert dest.stat().st_size==42565639,(dest.stat().st_size,raw_sha)
assert raw_sha==sha,raw_sha
records=[]
with zipfile.ZipFile(dest) as z:
 for spec in wanted:
  name=spec['family']+'_'+str(spec['lod'])+'.glb'
  members=[x for x in z.namelist() if x.endswith('/'+name) or x==name]
  assert len(members)==1,(name,members)
  raw=z.read(members[0]);digest=hashlib.sha256(raw).hexdigest();assert digest==spec['sha256'],(name,digest)
  path=base/'fixture/assets/meshy/characters'/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(raw)
  records.append({'member':members[0],'path':str(path.relative_to(base/'fixture')),'bytes':len(raw),'sha256':digest,'crc32':z.getinfo(members[0]).CRC})
receipt={'source_url':url,'archive_bytes':dest.stat().st_size,'archive_sha256':raw_sha,'payloads':records,'payload_bytes':sum(x['bytes'] for x in records),'verified_against':'91797c9ae35824a8b1ceae469bf4140357d24a55 full native original-model receipt','created_assets':False}
(base/'military_original_readback.json').write_text(json.dumps(receipt,indent=2)+'\n')
print(json.dumps(receipt))
