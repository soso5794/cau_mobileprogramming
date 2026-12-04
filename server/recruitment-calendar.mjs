// Calendar entries derived from canonical, unmasked recruitment membership.
// Never derive another account's calendar from a client-supplied participant list.
export const isRecruitmentEvent = e => Boolean(e?.recruitmentId) || e?.id?.startsWith('recruitment-');
export function recruitmentCalendar(profile, posts) {
  const previous = new Map((profile.events ?? []).filter(isRecruitmentEvent).map(e => [e.id, e]));
  const result = (profile.events ?? []).filter(e => !isRecruitmentEvent(e));
  for (const post of posts) {
    const i = post.recruitmentInput;
    if (post.isDemo || !post.authorId || !i || ![post.authorId, ...(post.participantIds ?? [])].includes(profile.id)) continue;
    const minutes = Math.ceil((Date.parse(i.end) - Date.parse(i.start)) / 60000);
    if (!Number.isFinite(minutes) || minutes < 1 || minutes > 1440) continue;
    const id = `recruitment-${post.id}`;
    result.push({id, recruitmentId: post.id, title: post.title.slice(0,60), sport: i.sport,
      start: i.start, minutes, place: i.place, notes: post.merged ? '병합 확정 모임 · 모집 상세에서 조건을 확인하세요.' : '참여 중인 모집 · 변경 및 참가 취소는 모집 상세에서 처리하세요.',
      completed: previous.get(id)?.completed ?? false});
  }
  return result;
}

// Profile edits may change only completion on linked events. Scheduling fields
// and existence remain controlled by the recruitment transaction.
export function preserveRecruitmentEvents(original, incoming) {
  return [...incoming.filter(e => !isRecruitmentEvent(e)), ...original.filter(isRecruitmentEvent).map(e => ({...e,
    completed: incoming.find(item => item.id === e.id)?.completed ?? e.completed}))];
}
