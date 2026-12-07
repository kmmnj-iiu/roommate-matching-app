"""시연용 학생 계정 60명 만들기 / 시연 기록 초기화

학교 명단으로 계정을 미리 만드는 것처럼, tools/demo_students.json 의 학생들(학번·이름·생년월일·닉네임·동)을
Firebase Auth 이메일/비밀번호 계정(학번@student.roomfit.app, 비밀번호 = 생년월일 6자리 YYMMDD)으로 만들고,
각자 로그인한 상태로 users/{uid} 에 학교 명단 정보와 닉네임, 생활 프로필을 저장한다.
생활 프로필(흡연·취침·기상·요일별 첫 수업·생활습관·중요도 순위)은 create 할 때마다 무작위로 새로 정한다.
EMPTY_PROFILE_IDS 의 학생(2026100001 김민준)은 생활 프로필 없이 명단 정보와 매칭 방식만 저장한다.
같은 프로필을 다시 만들려면 출력된 시드를 --seed 로 넘긴다.
(별도 관리자 키 없이 lib/config/firebase_config.dart 의 웹 API 키만 쓴다. Firestore 보안 규칙도 그대로 지킨다)

사용법 (프로젝트 폴더에서):
  python tools/demo_accounts.py create            # 계정 만들기 (이미 있으면 로그인해서 프로필만 새로 무작위 저장)
  python tools/demo_accounts.py create --seed 7   # 시드 7로 만든 프로필을 그대로 다시 저장
  python tools/demo_accounts.py reset    # 시연 기록 지우기: 시연 학생들의 확정(matches)·신청(likes)·쪽지(chats)
예전 비밀번호로 만든 계정이 있으면 create 가 그 비밀번호를 한 번 물어보고 생년월일로 바꾼다.
"""
# 화면에 보이지 않게 비밀번호를 입력받는 도구
import getpass
# JSON 읽기·쓰기
import json
# 파일 경로 다루기
import os
# 무작위 값 만들기
import random
# 정규식 (설정 파일에서 키를 찾을 때)
import re
# 명령줄 인자, 표준 입력
import sys
# 시간 (대기, 현재 시각)
import time
# HTTP 오류 타입
import urllib.error
# HTTP 요청 보내기
import urllib.request

# 프로젝트 최상위 폴더 (이 파일이 있는 tools/의 상위)
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
# 시연 학생 명단 파일 경로
STUDENTS = os.path.join(os.path.dirname(__file__), 'demo_students.json')
# 학번 뒤에 붙일 이메일 도메인 (앱과 같아야 한다)
EMAIL_DOMAIN = 'student.roomfit.app'
# 생활습관 6항목 (앱의 habitItems와 같은 순서)
HABIT_ITEMS = ['잠귀 예민도', '코골이 여부', '청소 빈도', '방 안 식사', '방 안 통화', '음주 빈도']
# 평일 요일 이름
WEEKDAYS = ['월', '화', '수', '목', '금']
# 첫 수업으로 쓸 수 있는 시각들
CLASSES = ['09:00', '10:00', '11:00', '13:00', '14:00']  # 첫 수업 시각 (12시는 없음)


# 앱의 Firebase 설정 파일에서 웹 API 키와 프로젝트 id를 읽는다
def firebase_config():
    # 설정 파일 전체 내용
    text = open(os.path.join(ROOT, 'lib', 'config', 'firebase_config.dart'), encoding='utf-8').read()
    # apiKey: '...' 부분에서 키를 꺼낸다
    api_key = re.search(r"apiKey:\s*'([^']+)'", text).group(1)
    # projectId: '...' 부분에서 프로젝트 id를 꺼낸다
    project = re.search(r"projectId:\s*'([^']+)'", text).group(1)
    # 둘을 돌려준다
    return api_key, project


# 웹 API 키와 프로젝트 id
API_KEY, PROJECT = firebase_config()
# Firestore REST 주소의 앞부분
FIRESTORE = f'https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents'


# HTTP 요청을 보내고 JSON 응답을 돌려준다 (오류면 RuntimeError)
def request(method, url, body=None, token=None):
    # 보낼 내용 (없으면 None, 있으면 JSON 바이트)
    data = None if body is None else json.dumps(body).encode('utf-8')
    # 요청 객체
    req = urllib.request.Request(url, data=data, method=method)
    # JSON으로 보낸다는 표시
    req.add_header('Content-Type', 'application/json')
    # 로그인 토큰이 있으면
    if token:
        # 인증 헤더에 넣는다
        req.add_header('Authorization', f'Bearer {token}')
    # 요청을 보낸다
    try:
        # 30초 제한으로 연다
        with urllib.request.urlopen(req, timeout=30) as res:
            # 응답 글자
            raw = res.read().decode('utf-8')
            # 내용이 있으면 JSON으로, 없으면 빈 dict
            return json.loads(raw) if raw else {}
    # HTTP 오류면
    except urllib.error.HTTPError as e:
        # 오류 내용
        detail = e.read().decode('utf-8')
        # 코드와 내용 앞부분으로 오류를 다시 던진다
        raise RuntimeError(f'{e.code} {detail[:300]}') from None


# ---------------------------------------------------------------- 로그인
# Firebase Auth REST 주소
AUTH = 'https://identitytoolkit.googleapis.com/v1/accounts'
# 예전 비밀번호 저장용
_old_password = None  # 예전 비밀번호 (필요할 때 한 번만 묻는다)


# 학번과 비밀번호로 로그인해 (토큰, uid)를 돌려준다
def sign_in(student_id, password):
    # 로그인 요청 내용
    body = {'email': f'{student_id}@{EMAIL_DOMAIN}', 'password': password, 'returnSecureToken': True}
    # 로그인 요청
    res = request('POST', f'{AUTH}:signInWithPassword?key={API_KEY}', body)
    # 토큰과 uid
    return res['idToken'], res['localId']


def sign_up_or_in(student_id, birth):
    """비밀번호를 생년월일로 해서 가입하거나 로그인한다. (idToken, uid, 새로 만들었는지)
    예전 비밀번호로 만든 계정이면 그 비밀번호로 로그인한 뒤 생년월일로 바꾼다."""
    # 함수 밖의 _old_password를 바꾸겠다는 표시
    global _old_password
    # 가입 요청 내용
    body = {'email': f'{student_id}@{EMAIL_DOMAIN}', 'password': birth, 'returnSecureToken': True}
    # 먼저 가입을 시도한다
    try:
        # 가입 요청
        res = request('POST', f'{AUTH}:signUp?key={API_KEY}', body)
        # 새로 가입됨
        return res['idToken'], res['localId'], True
    # 실패하면
    except RuntimeError as e:
        # 이미 있는 계정이 아니라 다른 오류면
        if 'EMAIL_EXISTS' not in str(e):
            # 그대로 던진다
            raise
    # 이미 있으면 생년월일로 로그인을 시도한다
    try:
        # 로그인 성공 (새로 만든 건 아님)
        return (*sign_in(student_id, birth), False)
    # 실패하면
    except RuntimeError as e:
        # 비밀번호가 틀린 게 아니면
        if 'INVALID' not in str(e):
            # 그대로 던진다
            raise
    # 예전 비밀번호를 아직 안 물어봤으면
    if _old_password is None:
        # 터미널이면 가려서 묻고, 아니면 표준 입력에서 한 줄 읽는다
        _old_password = (getpass.getpass('예전 시연 비밀번호 (생년월일로 바꾸려면 필요): ')
                         if sys.stdin.isatty() else sys.stdin.readline().strip())
    # 예전 비밀번호로 로그인
    token, uid = sign_in(student_id, _old_password)
    # 비밀번호를 생년월일로 바꾼다
    res = request('POST', f'{AUTH}:update?key={API_KEY}',
                  {'idToken': token, 'password': birth, 'returnSecureToken': True})
    # 새 토큰, uid, 새로 만든 건 아님
    return res['idToken'], uid, False


# ---------------------------------------------------------------- Firestore 값 변환
# 파이썬 값을 Firestore REST 형식 값으로 바꾼다
def to_value(v):
    # 참/거짓 (bool은 int보다 먼저 검사해야 한다)
    if isinstance(v, bool):
        # 불리언 값
        return {'booleanValue': v}
    # 정수
    if isinstance(v, int):
        # 정수 값 (REST에서는 글자로 보낸다)
        return {'integerValue': str(v)}
    # 글자
    if isinstance(v, str):
        # 문자열 값
        return {'stringValue': v}
    # 목록
    if isinstance(v, list):
        # 배열 값 (안의 값도 각각 변환)
        return {'arrayValue': {'values': [to_value(x) for x in v]}}
    # 그 밖의 타입은 지원하지 않는다
    raise TypeError(v)


# 분(0~1439, 넘으면 다음 날로 돌림)을 'HH:MM'으로
def hhmm(minutes):
    # 하루(1440분)로 나눈 나머지
    minutes %= 1440
    # 두 자리 시:분
    return f'{minutes // 60:02d}:{minutes % 60:02d}'


# 'HH:MM'을 분으로
def to_minutes(text):
    # 시와 분을 숫자로
    h, m = map(int, text.split(':'))
    # 총 분
    return h * 60 + m


# 시연 데이터가 골고루 섞이도록 항목마다 정한 인원 비율 (60명 기준. 실제 통계가 아니라 시연용으로 정한 값)
# create 할 때마다 누가 어떤 값을 갖는지만 무작위로 바뀌고, 항목별 인원 수는 늘 같다
MIX = {
    # 흡연 여부
    'smoking': {'O': 24, 'X': 36},  # 흡연 40%: 흡연·비흡연 그룹이 둘 다 넉넉하게
    # 잠귀 예민
    'light_sleeper': {'O': 30, 'X': 30},  # 잠귀 예민 50%
    # 코골이
    'snoring': {'O': 15, 'X': 45},  # 코골이 25%: 잠귀 예민한 학생과 부딪히는 쌍이 생기도록
    # 방 안 식사 (세 값 같은 인원)
    'eat_in_room': {'O': 20, 'X': 20, '상관없음': 20},
    # 방 안 통화 (세 값 같은 인원)
    'call_in_room': {'O': 20, 'X': 20, '상관없음': 20},
    # 주당 음주 횟수별 인원
    'drinking_per_week': {0: 9, 1: 14, 2: 14, 3: 10, 4: 8, 5: 5},
    # 주당 청소 횟수별 인원
    'cleaning_per_week': {1: 3, 2: 9, 3: 14, 4: 14, 5: 10, 6: 6, 7: 4},
}
# 매칭 방식: 반은 '알아서 매칭', 반은 '추천 보고 직접 고르기' (선생님 자동 배정과 학생 추천을 둘 다 시연)
PREFERENCE_MIX = {'auto': 30, 'choose': 30}
# 수업 없는 요일 확률
NO_CLASS_RATE = 0.12  # 요일마다 수업이 없을 확률
# 생활 프로필을 비워 두는 학생 (로그인하면 내 정보 등록 화면부터 시작하는 것을 시연).
# 이 학생 몫으로 뽑힌 프로필은 버리고 매칭 방식만 저장하므로, 나머지 59명의 항목별 인원은 MIX와 1명까지 다를 수 있다
EMPTY_PROFILE_IDS = {'2026100001'}


def deck(counts, n, rng):
    """정한 인원 비율대로 n명분 값을 만들어 섞는다 (n이 60이 아니면 비율로 맞춘다)"""
    # 비율의 합 (보통 60)
    total = sum(counts.values())
    # 값마다 비율만큼 반복해서 넣는다
    values = [v for v, c in counts.items() for _ in range(round(c * n / total))]
    # 반올림으로 모자라면 무작위 값으로 채우고 n개로 자른다
    values = (values + [rng.choice(list(counts)) for _ in range(n)])[:n]
    # 순서를 섞는다
    rng.shuffle(values)
    # n명분 값
    return values


def random_schedule(first, rng):
    """취침 23:00~05:00, 기상 07:00~13:00, 요일별 첫 수업 09~14시(12시 없음).
    first: 그 학생의 가장 이른 첫 수업 (아침형~오후형이 고르게 나오도록 바깥에서 나눠 준다)"""
    # 가장 이른 첫 수업의 위치
    k = CLASSES.index(first)
    # 다른 요일에 쓸 시각 후보
    near = CLASSES[k:k + 2]  # 다른 요일은 그 시각이나 바로 다음 시각
    # 요일마다: 대부분 후보 시각, 가끔 수업 없음
    daily = [rng.choice(near) if rng.random() > NO_CLASS_RATE else '수업 없음' for _ in WEEKDAYS]
    # 가장 이른 시각이 한 번도 안 나왔으면
    if first not in daily:
        # 아무 요일 하나를 그 시각으로 바꾼다
        daily[rng.randrange(len(daily))] = first
    # 조건에 맞는 취침·기상을 찾을 때까지 반복
    while True:
        # 기상: 07:00부터, 13:00와 첫 수업 30분 전 중 이른 시각까지, 10분 단위
        wake = rng.randrange(7 * 60, min(13 * 60, to_minutes(first) - 30) + 1, 10)  # 첫 수업 30분 전까지 기상
        # 취침: 기상에서 6~9시간을 거꾸로 뺀 시각 (전날 기준이라 1440을 더한다)
        sleep = wake + 1440 - rng.randrange(6 * 60, 9 * 60 + 1, 10)  # 6~9시간 잠
        # 취침이 범위 안이면
        if 23 * 60 <= sleep <= 29 * 60:  # 23:00 ~ 다음 날 05:00
            # 멈춘다
            break
    # 일정 값들
    return {
        # 취침 'HH:MM'
        'sleep': hhmm(sleep),
        # 기상 'HH:MM'
        'wake': hhmm(wake),
        # '월 09:00, 화 ...' 요약
        'first_class': ', '.join(f'{d} {v}' for d, v in zip(WEEKDAYS, daily)),
        # 요일별 목록
        'daily_first_classes': daily,
    }


def random_profiles(n, rng):
    """n명분 무작위 생활 프로필"""
    # 항목마다 n명분 값 묶음
    decks = {key: deck(counts, n, rng) for key, counts in MIX.items()}
    # 가장 이른 첫 수업: 다섯 시각에 같은 인원
    firsts = deck({c: 1 for c in CLASSES}, n, rng)  # 가장 이른 첫 수업: 다섯 시각에 같은 인원
    # 결과 목록
    profiles = []
    # 학생마다
    for i in range(n):
        # 습관 항목 복사
        priorities = HABIT_ITEMS[:]
        # 중요도 순서를 섞는다
        rng.shuffle(priorities)
        # 프로필 하나를 추가한다
        profiles.append({
            # 항목별 i번째 값
            **{key: decks[key][i] for key in MIX},
            # 취침·기상·첫 수업
            **random_schedule(firsts[i], rng),
            # 중요도 순서
            'rank3_priorities': priorities,
        })
    # 매칭 방식은 맨 마지막에 뽑는다 (예전 시드로 만든 생활 프로필이 그대로 나오도록)
    for profile, preference in zip(profiles, deck(PREFERENCE_MIX, n, rng)):
        # 매칭 방식 넣기
        profile['matching_preference'] = preference
    # n명분 프로필
    return profiles


# users 문서에 저장할 Firestore 필드들을 만든다
def profile_fields(student, uid, profile):
    # 저장할 값
    data = {
        # 학번
        'student_id': student['student_id'],
        # 실명
        'name': student['name'],
        # 생년월일
        'birth_date': student['birth'],
        # 닉네임
        'nickname': student['nickname'],
        # 동
        'dorm': student['dorm'],
        # 생활 프로필 (빈 학생은 매칭 방식만)
        **profile,
        # uid
        'uid': uid,
    }
    # 값마다 Firestore 형식으로
    fields = {k: to_value(v) for k, v in data.items()}
    # 저장 시각 (UTC)
    fields['updatedAt'] = {'timestampValue': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())}
    # 필드들
    return fields


# 시연 계정 만들기 (이미 있으면 프로필만 새로 저장)
def create(seed=None):
    # 명단 읽기
    students = json.load(open(STUDENTS, encoding='utf-8'))
    # 시드가 없으면
    if seed is None:
        # 무작위 시드
        seed = random.randrange(1_000_000)
    # 시드를 알려 준다
    print(f'생활 프로필 시드: {seed} (같은 프로필을 다시 만들려면 --seed {seed})')
    # 학생 수만큼 프로필을 만든다
    profiles = random_profiles(len(students), random.Random(seed))
    # 새로 만든 수, 이미 있던 수
    made = existed = 0
    # 학생마다 (1부터 번호)
    for i, (s, profile) in enumerate(zip(students, profiles), 1):
        # 프로필을 비워 둘 학생인지
        empty = s['student_id'] in EMPTY_PROFILE_IDS
        # 비워 둘 학생이면
        if empty:
            # 매칭 방식만 남긴다
            profile = {'matching_preference': profile['matching_preference']}
        # 가입하거나 로그인
        token, uid, is_new = sign_up_or_in(s['student_id'], s['birth'])
        # users/{uid} 문서를 통째로 덮어쓴다 (그 학생으로 로그인한 상태)
        request('PATCH', f'{FIRESTORE}/users/{uid}', {'fields': profile_fields(s, uid, profile)}, token)
        # 새로 만들었으면 1 증가
        made += is_new
        # 이미 있었으면 1 증가
        existed += not is_new
        # 진행 표시 글자
        note = '가입' if is_new else '이미 있음 → 프로필 갱신'
        # 진행 상황 출력
        print(f"[{i:2d}/{len(students)}] {s['student_id']} {s['name']} {note}{' (생활 프로필 비움)' if empty else ''}")
        # 잠깐 쉰다
        time.sleep(0.2)  # 가입 요청이 너무 몰리지 않게
    # 결과 출력
    print(f'완료: 새로 가입 {made}명, 기존 계정 {existed}명')


# ---------------------------------------------------------------- 시연 기록 초기화
# 컬렉션의 문서를 모두 읽는다 (300개씩 여러 페이지)
def list_docs(collection, token):
    # 모은 문서, 다음 페이지 토큰
    docs, page = [], None
    # 페이지가 끝날 때까지
    while True:
        # 이번 페이지 주소
        url = f'{FIRESTORE}/{collection}?pageSize=300' + (f'&pageToken={page}' if page else '')
        # 요청
        res = request('GET', url, token=token)
        # 문서를 모은다
        docs += res.get('documents', [])
        # 다음 페이지 토큰
        page = res.get('nextPageToken')
        # 없으면
        if not page:
            # 다 읽었다
            return docs


# 문서에서 문자열 필드 하나를 꺼낸다 (없으면 None)
def field(doc, name):
    # 필드 값 (없으면 빈 dict)
    v = doc.get('fields', {}).get(name, {})
    # 문자열 값
    return v.get('stringValue')


# 시연 학생들의 확정·신청·쪽지 기록을 지운다
def reset():
    # 명단 읽기
    students = json.load(open(STUDENTS, encoding='utf-8'))
    # 시연 학번들
    ids = {s['student_id'] for s in students}
    # 예전 샘플 학번(STU_/seed-)으로 남은 기록도 같이 지운다
    def is_demo(sid):
        # 명단에 있거나 예전 샘플 학번이면 True
        return sid in ids or (sid or '').startswith(('STU_', 'seed-'))

    # 첫 학생으로 로그인 (규칙상 로그인해야 읽고 지울 수 있다)
    token, _ = sign_in(students[0]['student_id'], students[0]['birth'])
    # 지운 개수
    deleted = {'matches': 0, 'likes': 0, 'chats': 0}

    # 확정 문서마다
    for doc in list_docs('matches', token):
        # 문서 id(학번)가 시연 학번이면
        if is_demo(doc['name'].rsplit('/', 1)[-1]):
            # 삭제
            request('DELETE', f"https://firestore.googleapis.com/v1/{doc['name']}", token=token)
            # 개수 증가
            deleted['matches'] += 1
    # 신청 문서마다
    for doc in list_docs('likes', token):
        # 보낸 사람이나 받는 사람이 시연 학번이면
        if is_demo(field(doc, 'fromId')) or is_demo(field(doc, 'toId')):
            # 삭제
            request('DELETE', f"https://firestore.googleapis.com/v1/{doc['name']}", token=token)
            # 개수 증가
            deleted['likes'] += 1
    # 쪽지방마다
    for doc in list_docs('chats', token):
        # 쪽지방 id (학번__학번)
        chat_id = doc['name'].rsplit('/', 1)[-1]
        # 둘 중 하나라도 시연 학번이면
        if any(is_demo(part) for part in chat_id.split('__')):
            # 그 방의 메시지마다
            for msg in list_docs(f'chats/{chat_id}/messages', token):
                # 메시지 삭제
                request('DELETE', f"https://firestore.googleapis.com/v1/{msg['name']}", token=token)
            # 쪽지방 문서 삭제
            request('DELETE', f"https://firestore.googleapis.com/v1/{doc['name']}", token=token)
            # 개수 증가
            deleted['chats'] += 1
    # 결과 출력
    print(f"지운 기록: 확정 {deleted['matches']}건, 신청 {deleted['likes']}건, 쪽지방 {deleted['chats']}개")


# 명령줄 인자를 보고 할 일을 고른다
def main():
    # 스크립트 이름을 뺀 인자들
    args = sys.argv[1:]
    # 'reset' 하나면
    if args[:1] == ['reset'] and len(args) == 1:
        # 초기화
        reset()
    # 'create' 하나면
    elif args[:1] == ['create'] and len(args) == 1:
        # 무작위 시드로 만들기
        create()
    # 'create --seed 숫자'면
    elif args[:1] == ['create'] and len(args) == 3 and args[1] == '--seed' and args[2].isdigit():
        # 그 시드로 만들기
        create(int(args[2]))
    # 그 밖이면
    else:
        # 사용법(맨 위 설명)을 출력하고
        print(__doc__)
        # 오류로 끝낸다
        sys.exit(1)


# 이 파일을 직접 실행했을 때만
if __name__ == '__main__':
    # main 실행
    main()
