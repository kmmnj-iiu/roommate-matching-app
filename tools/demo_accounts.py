"""시연용 학생 계정 60명 만들기 / 시연 기록 초기화

앱의 회원가입과 같은 방식(Firebase Auth 이메일/비밀번호, 학번@student.roomfit.app)으로
tools/demo_students.json 의 학생들을 실제로 가입시키고, 각자 로그인한 상태로 users/{uid} 프로필을 저장한다.
(별도 관리자 키 없이 lib/config/firebase_config.dart 의 웹 API 키만 쓴다. Firestore 보안 규칙도 그대로 지킨다)

사용법 (프로젝트 폴더에서):
  python tools/demo_accounts.py create   # 계정 만들기 (이미 있으면 로그인해서 프로필만 다시 저장)
  python tools/demo_accounts.py reset    # 시연 기록 지우기: 시연 학생들의 확정(matches)·신청(likes)·쪽지(chats)
비밀번호는 실행할 때 입력한다 (60명 모두 같은 비밀번호, 6자 이상). 저장소에는 비밀번호를 남기지 않는다.
"""
import getpass
import json
import os
import random
import re
import sys
import time
import urllib.error
import urllib.request

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
STUDENTS = os.path.join(os.path.dirname(__file__), 'demo_students.json')
EMAIL_DOMAIN = 'student.roomfit.app'
HABIT_ITEMS = ['잠귀 예민도', '코골이 여부', '청소 빈도', '방 안 식사', '방 안 통화', '음주 빈도']
WEEKDAYS = ['월', '화', '수', '목', '금']


def firebase_config():
    text = open(os.path.join(ROOT, 'lib', 'config', 'firebase_config.dart'), encoding='utf-8').read()
    api_key = re.search(r"apiKey:\s*'([^']+)'", text).group(1)
    project = re.search(r"projectId:\s*'([^']+)'", text).group(1)
    return api_key, project


API_KEY, PROJECT = firebase_config()
FIRESTORE = f'https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents'


def request(method, url, body=None, token=None):
    data = None if body is None else json.dumps(body).encode('utf-8')
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header('Content-Type', 'application/json')
    if token:
        req.add_header('Authorization', f'Bearer {token}')
    try:
        with urllib.request.urlopen(req, timeout=30) as res:
            raw = res.read().decode('utf-8')
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode('utf-8')
        raise RuntimeError(f'{e.code} {detail[:300]}') from None


# ---------------------------------------------------------------- 로그인
def sign_up_or_in(student_id, password):
    """새로 가입하고, 이미 있는 학번이면 로그인한다. (idToken, uid, 새로 만들었는지)"""
    email = f'{student_id}@{EMAIL_DOMAIN}'
    body = {'email': email, 'password': password, 'returnSecureToken': True}
    auth = 'https://identitytoolkit.googleapis.com/v1/accounts'
    try:
        res = request('POST', f'{auth}:signUp?key={API_KEY}', body)
        return res['idToken'], res['localId'], True
    except RuntimeError as e:
        if 'EMAIL_EXISTS' not in str(e):
            raise
    res = request('POST', f'{auth}:signInWithPassword?key={API_KEY}', body)
    return res['idToken'], res['localId'], False


# ---------------------------------------------------------------- Firestore 값 변환
def to_value(v):
    if isinstance(v, bool):
        return {'booleanValue': v}
    if isinstance(v, int):
        return {'integerValue': str(v)}
    if isinstance(v, str):
        return {'stringValue': v}
    if isinstance(v, list):
        return {'arrayValue': {'values': [to_value(x) for x in v]}}
    raise TypeError(v)


def profile_fields(student, uid, rng):
    # "월 09:00, 화 없음, ..." → 요일별 5칸 ('없음'은 앱의 '수업 없음')
    by_day = dict(part.strip().split(' ', 1) for part in student['first_class'].split(','))
    daily = [by_day.get(d, '없음') for d in WEEKDAYS]
    daily = ['수업 없음' if v == '없음' else v for v in daily]
    priorities = HABIT_ITEMS[:]
    rng.shuffle(priorities)  # 학생마다 다른 중요도 순위 (항상 같은 결과가 나오도록 시드 고정)
    data = {
        'student_id': student['student_id'],
        'name': student['name'],
        'dorm': student['dorm'],
        'smoking': student['smoking'],
        'sleep': student['sleep'],
        'wake': student['wake'],
        'first_class': ', '.join(f'{d} {v}' for d, v in zip(WEEKDAYS, daily)),
        'daily_first_classes': daily,
        'drinking_per_week': student['drinking_per_week'],
        'cleaning_per_week': student['cleaning_per_week'],
        'eat_in_room': student['eat_in_room'],
        'call_in_room': student['call_in_room'],
        'light_sleeper': student['light_sleeper'],
        'snoring': student['snoring'],
        'rank3_priorities': priorities,
        'matching_preference': 'choose',
        'uid': uid,
    }
    fields = {k: to_value(v) for k, v in data.items()}
    fields['updatedAt'] = {'timestampValue': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())}
    return fields


def create(password):
    students = json.load(open(STUDENTS, encoding='utf-8'))
    rng = random.Random(20261)
    made = existed = 0
    for i, s in enumerate(students, 1):
        token, uid, is_new = sign_up_or_in(s['student_id'], password)
        request('PATCH', f'{FIRESTORE}/users/{uid}', {'fields': profile_fields(s, uid, rng)}, token)
        made += is_new
        existed += not is_new
        print(f"[{i:2d}/{len(students)}] {s['student_id']} {s['name']} {'가입' if is_new else '이미 있음 → 프로필 갱신'}")
        time.sleep(0.2)  # 가입 요청이 너무 몰리지 않게
    print(f'완료: 새로 가입 {made}명, 기존 계정 {existed}명')


# ---------------------------------------------------------------- 시연 기록 초기화
def list_docs(collection, token):
    docs, page = [], None
    while True:
        url = f'{FIRESTORE}/{collection}?pageSize=300' + (f'&pageToken={page}' if page else '')
        res = request('GET', url, token=token)
        docs += res.get('documents', [])
        page = res.get('nextPageToken')
        if not page:
            return docs


def field(doc, name):
    v = doc.get('fields', {}).get(name, {})
    return v.get('stringValue')


def reset(password):
    students = json.load(open(STUDENTS, encoding='utf-8'))
    ids = {s['student_id'] for s in students}
    # 예전 샘플 학번(STU_/seed-)으로 남은 기록도 같이 지운다
    def is_demo(sid):
        return sid in ids or (sid or '').startswith(('STU_', 'seed-'))

    token, _, _ = sign_up_or_in(students[0]['student_id'], password)
    deleted = {'matches': 0, 'likes': 0, 'chats': 0}

    for doc in list_docs('matches', token):
        if is_demo(doc['name'].rsplit('/', 1)[-1]):
            request('DELETE', f"https://firestore.googleapis.com/v1/{doc['name']}", token=token)
            deleted['matches'] += 1
    for doc in list_docs('likes', token):
        if is_demo(field(doc, 'fromId')) or is_demo(field(doc, 'toId')):
            request('DELETE', f"https://firestore.googleapis.com/v1/{doc['name']}", token=token)
            deleted['likes'] += 1
    for doc in list_docs('chats', token):
        chat_id = doc['name'].rsplit('/', 1)[-1]
        if any(is_demo(part) for part in chat_id.split('__')):
            for msg in list_docs(f'chats/{chat_id}/messages', token):
                request('DELETE', f"https://firestore.googleapis.com/v1/{msg['name']}", token=token)
            request('DELETE', f"https://firestore.googleapis.com/v1/{doc['name']}", token=token)
            deleted['chats'] += 1
    print(f"지운 기록: 확정 {deleted['matches']}건, 신청 {deleted['likes']}건, 쪽지방 {deleted['chats']}개")


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ('create', 'reset'):
        print(__doc__)
        sys.exit(1)
    password = getpass.getpass('시연 계정 비밀번호 (6자 이상): ') if sys.stdin.isatty() else sys.stdin.readline().strip()
    if len(password) < 6:
        sys.exit('비밀번호는 6자 이상이어야 해요.')
    (create if sys.argv[1] == 'create' else reset)(password)


if __name__ == '__main__':
    main()
