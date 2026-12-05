import 'package:exercise_assist/community/community_data.dart';
import 'package:exercise_assist/community/recruitment_matcher.dart';
import 'package:exercise_assist/members/member_models.dart';
import 'package:exercise_assist/recruitment/recruitment.dart';
import 'package:exercise_assist/recruitment/recruitment_location.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026,12,4,10);
final day = DateTime(2026,12,5,19);
final me = MemberProfile(id:'me',email:'',nickname:'나',sports:['농구'],favorites:{'농구'},common:{'region':'동작구','times':'주말 저녁'},answers:{'농구':{'positions':'포인트가드','activityType':'3대3','duration':'60분','skill':'중급'}});
final author = MemberProfile(id:'host',email:'',nickname:'주최자',sports:['농구'],common:{'purposes':'친목·취미'},answers:{'농구':{'skill':'중급','playerBackground':'없음'}});
RecruitmentPreview post(String id,{String sport='농구',DateTime? start,String owner='host',bool merged=false,List<String> participants=const [],String address='서울 동작구',Map<String,String> fields=const {'경기 방식':'3대3','모집 포지션':'가드, 센터'}}){
  final d=start??day;
  return RecruitmentPreview(id:id,sport:sport,title:id,time:'',place:'코트',condition:'',people:'',description:'',equipment:'',isDemo:false,authorId:owner,merged:merged,participantIds:participants,recruitmentInput:RecruitmentInput(sport:sport,start:d,end:d.add(const Duration(hours:1)),place:'코트',minPeople:2,maxPeople:3,intensity:'보통',fields:fields,details:'',allowMerge:true,location:RecruitmentLocation(name:'코트',address:address,latitude:37.5,longitude:126.9)));
}
List<RecruitmentMatch> search(List<RecruitmentPreview> posts, [RecruitmentFilter filter=const RecruitmentFilter()])=>RecruitmentMatcher.search(posts:posts,filter:filter,me:me,profiles:[author],now:now);
void main(){
  test('default interests and profile ranking',(){
    final r=search([post('away',address:'서울 강남구'),post('near'),post('run',sport:'런닝')]);
    expect(r.map((e)=>e.post.id),['near','away']);
    expect(r.first.reasons,contains('활동 지역 일치'));
    expect(r.first.reasons,contains('모집 포지션 호환'));
  });
  test('explicit sport overrides interests and filters combine with AND',(){
    final r=search([post('run',sport:'런닝',fields:{'목표 거리':'5km','목표 페이스':'6~7분/km'}),post('basket'),post('run-other',sport:'런닝',start:day.add(const Duration(days:1)),fields:{'목표 거리':'5km'})],RecruitmentFilter(sport:'런닝',date:day,values:{'목표 거리':'5km','목표 페이스':'6~7분/km'}));
    expect(r.map((e)=>e.post.id),['run']);
  });
  test('missing structured date or author data is excluded only when requested',(){
    expect(search([demoRecruitments.first]).length,1);
    expect(search([demoRecruitments.first],RecruitmentFilter(date:day)),isEmpty);
    expect(search([post('unknown',owner:'unknown'),post('known')],const RecruitmentFilter(values:{'작성자 실력':'중급'})).map((e)=>e.post.id),['known']);
  });
  test('past, full, merged and own posts do not appear in recommendations',(){
    expect(search([post('past',start:now.subtract(const Duration(hours:2))),post('full',participants:['a','b']),post('merged',merged:true),post('own',owner:'me'),post('open')]).map((e)=>e.post.id),['open']);
  });
  test('pace boundaries and multi-valued positions',(){
    expect(RecruitmentMatcher.paceBand('5:59'),'5~6분/km');
    expect(RecruitmentMatcher.paceBand('6:00'),'6~7분/km');
    expect(RecruitmentMatcher.paceBand('7:00'),'7분/km 이상');
    expect(RecruitmentMatcher.paceBand('모름'),isNull);
    expect(RecruitmentMatcher.matches(post('p'),const RecruitmentFilter(values:{'모집 포지션':'센터'}),author),isTrue);
    expect(RecruitmentMatcher.matches(post('p'),const RecruitmentFilter(values:{'모집 포지션':'포워드'}),author),isFalse);
  });
}
