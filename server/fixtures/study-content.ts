/**
 * The committed lesson content the fixtures write (fixtures-covers-and-themes D9/D10): per study, a title, wording and,
 * where the lesson's shape needs them, a King James excerpt and a poll. No AI or network call at reset. Each lesson
 * takes one of six page shapes by its position, so neighbours differ.
 */
import { bibleDocument, pollDocument, scriptureBlock, textBlock, textDocument, textObject, videoDocument, writeDocument, youtubeDocument } from './activity-documents.js'
import { fixtureId } from './ids.js'

export interface LessonExcerpt {
  reference: string
  bookNumber: number
  chapter: number
  verseStart: number
  verseEnd: number
  /** One string per verse, no verse number. */
  verses: string[]
}

export interface LessonContent {
  title: string
  /** The passage the lesson is on, e.g. "John 3". */
  reference?: string
  /** The text page's words. */
  text: string
  /** The write prompt. */
  prompt: string
  excerpt?: LessonExcerpt
  poll?: { question: string; options: string[] }
}

export type PageKind = 'text' | 'bible' | 'video' | 'youtube' | 'write' | 'poll'

export const SHAPES: Record<number, PageKind[]> = {
  1: ['text', 'bible', 'write'],
  2: ['text', 'video', 'write'],
  3: ['bible', 'poll', 'text'],
  4: ['text', 'youtube', 'write'],
  5: ['bible', 'text', 'poll', 'write'],
  6: ['text', 'write'],
}

/** The shape (1–6) of the lesson at `position`, counted from 1. */
export const shapeOf = (position: number): number => ((position - 1) % 6) + 1

export interface ShapePage {
  kind: PageKind
  title: string
  document: unknown
  estimatedSeconds?: number
}

const excerptPages = (e: LessonExcerpt) => {
  const point = (verse: number) => ({ book: e.bookNumber, chapter: e.chapter, verse })
  return {
    blocks: [
      textBlock({ id: 'b1', role: 'citation', text: e.reference, size: 14, weight: 700 }),
      scriptureBlock({
        id: 'b2',
        text: e.verses.join('\n'),
        startNumber: e.verseStart,
        reference: { start: point(e.verseStart), end: point(e.verseEnd), translation: 'ENGKJV' },
      }),
    ],
    passages: [
      { bookNumber: e.bookNumber, chapterStart: e.chapter, verseStart: e.verseStart, chapterEnd: e.chapter, verseEnd: e.verseEnd, translation: 'ENGKJV' },
    ],
  }
}

/** The pages of one lesson, in its shape's order; ids and keys are the caller's. */
export function shapePages(lesson: LessonContent, position: number): ShapePage[] {
  return SHAPES[shapeOf(position)].map((kind): ShapePage => {
    switch (kind) {
      case 'text':
        return { kind, title: 'Read', document: textDocument([textObject({ id: 'o1', role: 'body', text: lesson.text, size: 22 })]) }
      case 'bible': {
        const { blocks, passages } = excerptPages(lesson.excerpt!)
        return { kind, title: lesson.excerpt!.reference, document: bibleDocument(blocks, passages) }
      }
      case 'write':
        return { kind, title: 'Reflect', document: writeDocument({ title: lesson.prompt }) }
      case 'poll':
        return {
          kind,
          title: 'Poll',
          document: pollDocument({
            prompt: lesson.poll!.question,
            options: lesson.poll!.options.map((label, i) => ({ id: 'abcd'[i], label })),
          }),
        }
      case 'video':
        return { kind, title: 'Watch', document: videoDocument(fixtureId('video', 1)), estimatedSeconds: 1200 }
      case 'youtube':
        return { kind, title: 'Watch: Overview', document: youtubeDocument('G-2e9mMf7E8') }
    }
  })
}

const L = (title: string, text: string, prompt: string, extra: Partial<LessonContent> = {}): LessonContent => ({ title, text, prompt, ...extra })
const X = (reference: string, bookNumber: number, chapter: number, verseStart: number, verses: string[]): LessonExcerpt => ({
  reference, bookNumber, chapter, verseStart, verseEnd: verseStart + verses.length - 1, verses,
})
const P = (question: string, ...options: string[]) => ({ question, options })

const FOUNDATIONS: LessonContent[] = [
  L('Made in God\'s Image', 'Before anything else was said about you, God said you were made like him. Your worth was settled at the very start of the story.', 'Where do you most need to remember that you were made on purpose?',
    { reference: 'Genesis 1:26-27', excerpt: X('Genesis 1:26-27', 1, 1, 26, [
      'And God said, Let us make man in our image, after our likeness: and let them have dominion over the fish of the sea, and over the fowl of the air, and over the cattle, and over all the earth, and over every creeping thing that creepeth upon the earth.',
      'So God created man in his own image, in the image of God created he him; male and female created he them.']) }),
  L('Why Faith Matters', 'Faith is not a feeling we wait for. It is a way of leaning our weight on someone we cannot see, one ordinary day at a time.', 'Describe a moment this week when you had to trust without seeing the outcome.'),
  L('Trusting God\'s Word', 'Our own understanding is a small lamp. Today we practise setting it down long enough to hear what God has already said.', 'What is one thing you keep trying to figure out alone?',
    { reference: 'Proverbs 3:5-6', excerpt: X('Proverbs 3:5-6', 20, 3, 5, [
      'Trust in the LORD with all thine heart; and lean not unto thine own understanding.',
      'In all thy ways acknowledge him, and he shall direct thy paths.']),
      poll: P('What makes trusting God hardest right now?', 'Uncertainty', 'Past disappointment', 'Busyness', 'Doubt about myself') }),
  L('Learning to Pray', 'Prayer is simply talking with God the way you would with a friend who already knows you. Start plain and honest, and let it grow from there.', 'Write a short prayer in your own words, as if no one will read it.'),
  L('The Lord Is My Shepherd', 'A shepherd leads, feeds and guards. Slow down and let these familiar lines say what they have always said about who is looking after you.', 'Which part of the shepherd\'s care do you most need today?',
    { reference: 'Psalm 23:1-3', excerpt: X('Psalm 23:1-3', 19, 23, 1, [
      'The LORD is my shepherd; I shall not want.',
      'He maketh me to lie down in green pastures: he leadeth me beside the still waters.',
      'He restoreth my soul: he leadeth me in the paths of righteousness for his name\'s sake.']),
      poll: P('Which picture of the shepherd speaks to you most?', 'Green pastures', 'Still waters', 'Restored soul', 'Right paths') }),
  L('Reading Scripture Daily', 'A small reading every day does more than a long one once in a while. Choose a time, a place and a few quiet minutes you can keep.', 'When and where will you read this week, and what might get in the way?'),
  L('What Faith Looks Like', 'Faith shows up in what we do while the answer is still pending. Read how the writer of Hebrews describes it, then look for it in your own life.', 'Where is faith asking you to act before you can see?',
    { reference: 'Hebrews 11:1-2', excerpt: X('Hebrews 11:1-2', 58, 11, 1, [
      'Now faith is the substance of things hoped for, the evidence of things not seen.',
      'For by it the elders obtained a good report.']) }),
  L('Walking With Others', 'Nobody grows alone for long. Faith deepens in the company of people who will pray for you, tell you the truth and stay.', 'Who is one person you could walk alongside this month?'),
  L('Called to Love', 'Love is the proof of a changed life, and it is patient work. Read this old description slowly and measure your week against it.', 'Which line of this passage is hardest for you to live out?',
    { reference: '1 Corinthians 13:4-7', excerpt: X('1 Corinthians 13:4-7', 46, 13, 4, [
      'Charity suffereth long, and is kind; charity envieth not; charity vaunteth not itself, is not puffed up,',
      'Doth not behave itself unseemly, seeketh not her own, is not easily provoked, thinketh no evil;',
      'Rejoiceth not in iniquity, but rejoiceth in the truth;',
      'Beareth all things, believeth all things, hopeth all things, endureth all things.']),
      poll: P('Which of these do you find easiest?', 'Being patient', 'Being kind', 'Staying hopeful') }),
  L('Forgiving as We Are Forgiven', 'Holding a grudge feels like protection but works like a chain. Forgiveness is how we put down what was never ours to carry.', 'Is there someone you are ready to begin forgiving? Write what that first step could be.'),
  L('Anxious for Nothing', 'Worry rehearses trouble that may never come. Paul offers another habit: turn each concern into a request and hand it over.', 'List what is weighing on you, then turn each item into a one-line prayer.',
    { reference: 'Philippians 4:6-7', excerpt: X('Philippians 4:6-7', 50, 4, 6, [
      'Be careful for nothing; but in every thing by prayer and supplication with thanksgiving let your requests be made known unto God.',
      'And the peace of God, which passeth all understanding, shall keep your hearts and minds through Christ Jesus.']),
      poll: P('How do you usually handle worry?', 'I carry it quietly', 'I talk to a friend', 'I pray about it', 'I stay busy') }),
  L('Serving Quietly', 'Some of the best work is never noticed. Serving without an audience trains the heart to care more about people than praise.', 'What small act of service could you do this week without telling anyone?'),
  L('Strength for the Weary', 'Everyone runs out eventually, even the young and strong. The promise here is for the tired: waiting on God is not wasted time.', 'Where do you feel most worn down, and what would renewal look like?',
    { reference: 'Isaiah 40:30-31', excerpt: X('Isaiah 40:30-31', 23, 40, 30, [
      'Even the youths shall faint and be weary, and the young men shall utterly fall:',
      'But they that wait upon the LORD shall renew their strength; they shall mount up with wings as eagles; they shall run, and not be weary; and they shall walk, and not faint.']) }),
  L('Honest Doubts', 'Doubt is not the opposite of faith. It is often faith asking for more. Bring your questions out into the open instead of burying them.', 'What question have you been afraid to ask out loud?'),
  L('Light for the Path', 'You rarely need to see the whole road, only the next step. Scripture lights what is just ahead of your feet.', 'What decision in front of you needs light for the next step?',
    { reference: 'Psalm 119:105', excerpt: X('Psalm 119:105', 19, 119, 105, ['Thy word is a lamp unto my feet, and a light unto my path.']),
      poll: P('How clear is your next step right now?', 'Very clear', 'Somewhat clear', 'Foggy') }),
  L('Generosity at Home', 'Generosity starts close to home, with time, attention and patience given freely to the people who share your table.', 'How could you give something of yourself to someone in your household today?'),
  L('Seeking First the Kingdom', 'Where we put first things decides what follows. Jesus invites us to reorder our days around what matters most and trust the rest to him.', 'What would change in your week if you put God first on purpose?',
    { reference: 'Matthew 6:33', excerpt: X('Matthew 6:33', 40, 6, 33, ['But seek ye first the kingdom of God, and his righteousness; and all these things shall be added unto you.']),
      poll: P('What usually takes first place in your day?', 'Work', 'Family', 'My phone', 'Quiet time with God') }),
  L('Rest for the Soul', 'Rest is not laziness. It is a rhythm God built into the week, and a quiet way of saying the world does not depend on you.', 'What would a real day of rest look like for you?'),
  L('The Great Commission', 'Jesus ends with a sending, and a promise. We go, but we do not go alone, and the ordinary places we live are the field.', 'Who in your daily life could use a word of encouragement from you?',
    { reference: 'Matthew 28:19-20', excerpt: X('Matthew 28:19-20', 40, 28, 19, [
      'Go ye therefore, and teach all nations, baptizing them in the name of the Father, and of the Son, and of the Holy Ghost:',
      'Teaching them to observe all things whatsoever I have commanded you: and, lo, I am with you alway, even unto the end of the world. Amen.']) }),
  L('Keeping the Faith', 'Faith is kept the way a fire is kept: a little fuel, regularly. Look back at what has held you steady and plan to keep feeding it.', 'What habit has most helped your faith, and how will you protect it?'),
  L('Finishing Well', 'Paul wrote near the end of a hard road and still sounded glad. Finishing well means staying faithful, not being flawless.', 'How would you like to be remembered when your story is told?',
    { reference: '2 Timothy 4:7-8', excerpt: X('2 Timothy 4:7-8', 55, 4, 7, [
      'I have fought a good fight, I have finished my course, I have kept the faith:',
      'Henceforth there is laid up for me a crown of righteousness, which the Lord, the righteous judge, shall give me at that day: and not to me only, but unto all them also that love his appearing.']),
      poll: P('What do you most want to finish well?', 'My work', 'My family life', 'My faith', 'A particular goal') }),
]

const J = (n: number) => `John ${n}`
const JN = (reference: string, chapter: number, verseStart: number, verses: string[]) => X(reference, 43, chapter, verseStart, verses)

const JOHN: LessonContent[] = [
  L('The Word Became Flesh', 'John begins before the beginning. The one who made everything stepped into the world, and this study walks beside him through every chapter.', 'What does it mean to you that God came near?',
    { reference: J(1), excerpt: JN('John 1:1-3', 1, 1, [
      'In the beginning was the Word, and the Word was with God, and the Word was God.',
      'The same was in the beginning with God.',
      'All things were made by him; and without him was not any thing made that was made.']) }),
  L('Water Into Wine', 'At a wedding that ran short of wine, Jesus quietly did the first of his signs. Watch how he works through servants who simply obey.', 'Where might Jesus be asking you to simply do what he says?', { reference: J(2) }),
  L('Born From Above', 'Nicodemus came at night with questions, and Jesus answered with the clearest summary of the gospel in the book.', 'What would it mean to be changed from the inside?',
    { reference: J(3), excerpt: JN('John 3:16-17', 3, 16, [
      'For God so loved the world, that he gave his only begotten Son, that whosoever believeth in him should not perish, but have everlasting life.',
      'For God sent not his Son into the world to condemn the world; but that the world through him might be saved.']),
      poll: P('Which word in this passage stands out to you?', 'Loved', 'Gave', 'Believeth', 'Saved') }),
  L('Living Water at the Well', 'Jesus meets a woman nobody else would speak to and offers her water that satisfies. Her story shows who he reaches for first.', 'What are you thirsty for that keeps coming back?', { reference: J(4) }),
  L('Healing at Bethesda', 'A man waited thirty-eight years beside a pool, and Jesus asked him a plain question. Some hope has to be spoken aloud.', 'What are you waiting for, and do you want to be made well?',
    { reference: J(5), excerpt: JN('John 5:24', 5, 24, [
      'Verily, verily, I say unto you, He that heareth my word, and believeth on him that sent me, hath everlasting life, and shall not come into condemnation; but is passed from death unto life.']),
      poll: P('How does this promise land with you today?', 'With relief', 'With wonder', 'With questions') }),
  L('Bread From Heaven', 'A crowd was fed, then followed Jesus for more bread. He tried to turn their appetite toward something that lasts.', 'What are you seeking from Jesus: the gift or the giver?', { reference: J(6) }),
  L('Rivers of Living Water', 'On the great day of the feast, Jesus stood and called out to anyone who was thirsty. The invitation is still open.', 'What would it look like to come and drink this week?',
    { reference: J(7), excerpt: JN('John 7:37-38', 7, 37, [
      'In the last day, that great day of the feast, Jesus stood and cried, saying, If any man thirst, let him come unto me, and drink.',
      'He that believeth on me, as the scripture hath said, out of his belly shall flow rivers of living water.']) }),
  L('The Light of the World', 'Jesus calls himself the light, and then people in the dark argue with him. Light does not shout; it simply shows what is there.', 'What is one area of your life that needs more light?', { reference: J(8) }),
  L('Eyes Opened at Last', 'A man born blind is given sight, and the questions that follow reveal who really cannot see. His answer is the simplest testimony there is.', 'What is the one thing you know that you did not know before?',
    { reference: J(9), excerpt: JN('John 9:25', 9, 25, [
      'He answered and said, Whether he be a sinner or no, I know not: one thing I know, that, whereas I was blind, now I see.']),
      poll: P('Which part of the healing story do you relate to?', 'The blind man', 'The neighbours', 'The questioners') }),
  L('The Good Shepherd', 'Jesus says he knows his sheep by name and lays down his life for them. We are known before we ever speak.', 'What does it mean to you to be known by name?', { reference: J(10) }),
  L('Lazarus Come Out', 'Jesus wept at a grave, and then called a dead man out of it. Grief and hope sit side by side in this chapter.', 'What in your life feels beyond hope, and what would you ask Jesus to say over it?',
    { reference: J(11), excerpt: JN('John 11:25-26', 11, 25, [
      'Jesus said unto her, I am the resurrection, and the life: he that believeth in me, though he were dead, yet shall he live:',
      'And whosoever liveth and believeth in me shall never die. Believest thou this?']),
      poll: P('How would you answer his question, "Believest thou this?"', 'Yes', 'I want to', 'I am not sure') }),
  L('A Costly Jar of Perfume', 'Mary poured out something precious and was criticised for it. Extravagant love rarely looks sensible to onlookers.', 'What is the most precious thing you could offer, and what holds you back?', { reference: J(12) }),
  L('Washing the Disciples\' Feet', 'The teacher knelt with a towel and did a servant\'s work. Then he gave his friends a command that sums up all the rest.', 'Whose feet could you wash this week, in whatever way fits?',
    { reference: J(13), excerpt: JN('John 13:34-35', 13, 34, [
      'A new commandment I give unto you, That ye love one another; as I have loved you, that ye also love one another.',
      'By this shall all men know that ye are my disciples, if ye have love one to another.']) }),
  L('The Way, Truth, Life', 'On the night before the cross, Jesus comforted troubled friends. Do not be afraid, he said, there is a place and a way.', 'What troubles your heart tonight, and what would it be to hand it over?', { reference: J(14) }),
  L('Abiding in the Vine', 'A branch does not strain to produce fruit; it stays connected. The whole chapter is about staying close.', 'What helps you stay connected to Jesus, and what pulls you away?',
    { reference: J(15), excerpt: JN('John 15:12-13', 15, 12, [
      'This is my commandment, That ye love one another, as I have loved you.',
      'Greater love hath no man than this, that a man lay down his life for his friends.']),
      poll: P('What does staying connected look like for you?', 'Daily reading', 'Prayer', 'Community', 'Quiet') }),
  L('The Spirit of Truth', 'Jesus told his friends he was leaving and promised they would not be alone. The Helper would come and keep teaching them.', 'How have you noticed the Spirit guiding you recently?', { reference: J(16) }),
  L('Jesus Prays for Us', 'We get to overhear Jesus praying, and he is praying for us. Listen for what he asks the Father to do for those who follow.', 'What do you notice he asks for?',
    { reference: J(17), excerpt: JN('John 17:3', 17, 3, [
      'And this is life eternal, that they might know thee the only true God, and Jesus Christ, whom thou hast sent.']),
      poll: P('What does "knowing God" mean to you?', 'Trusting him', 'Spending time with him', 'Obeying him') }),
  L('Arrest in the Garden', 'In a garden at night, the soldiers came and Jesus stepped forward. Peter swung a sword, and Jesus stopped him.', 'When have you reached for a quick fix instead of trusting?', { reference: J(18) }),
  L('It Is Finished', 'The cross is not a defeat in John\'s telling but a completion. Jesus finished the work he was sent to do.', 'What does it mean to you that the work is finished?',
    { reference: J(19), excerpt: JN('John 19:30', 19, 30, [
      'When Jesus therefore had received the vinegar, he said, It is finished: and he bowed his head, and gave up the ghost.']) }),
  L('An Empty Tomb', 'Mary came in the dark expecting a grave and found it open. Morning breaks on the first day of the week.', 'What would it mean to hear your name spoken the way Mary did?', { reference: J(20) }),
  L('Breakfast on the Beach', 'The risen Jesus cooked fish and asked Peter a question three times. Failure is not the end of the story.', 'Where do you need to hear a fresh invitation to follow?',
    { reference: J(21), excerpt: JN('John 21:15', 21, 15, [
      'So when they had dined, Jesus saith to Simon Peter, Simon, son of Jonas, lovest thou me more than these? He saith unto him, Yea, Lord; thou knowest that I love thee. He saith unto him, Feed my lambs.']),
      poll: P('How would you answer, "Lovest thou me?"', 'Yes, with all my heart', 'Yes, though I fail', 'Help me love you more') }),
  L('Five Loaves, Two Fish', 'A boy\'s small lunch became enough for thousands. Jesus often begins with what looks too little.', 'What small thing could you place in his hands?', { reference: 'John 6:1-14' }),
  L('Truth That Sets Free', 'Staying in Jesus\' words leads to knowing the truth, and the truth sets us free. Freedom here is a gift received, not an achievement.', 'What do you hope to be freed from?',
    { reference: 'John 8:31-32', excerpt: JN('John 8:31-32', 8, 31, [
      'Then said Jesus to those Jews which believed on him, If ye continue in my word, then are ye my disciples indeed;',
      'And ye shall know the truth, and the truth shall make you free.']),
      poll: P('What helps you keep going in his word?', 'A set time', 'A friend', 'A reading plan', 'A study like this') }),
  L('Mary Anoints Jesus', 'Six days before the Passover, a woman poured perfume on Jesus\' feet and wiped them with her hair. The house filled with the fragrance.', 'What might it look like to honour Jesus openly?', { reference: 'John 12:1-8' }),
  L('Hearing the Shepherd\'s Voice', 'The sheep know the voice of their shepherd. In a noisy world, learning that voice is the work of a lifetime.', 'Where do you most clearly hear the shepherd\'s voice?',
    { reference: 'John 10:27-28', excerpt: JN('John 10:27-28', 10, 27, [
      'My sheep hear my voice, and I know them, and they follow me:',
      'And I give unto them eternal life; and they shall never perish, neither shall any man pluck them out of my hand.']) }),
  L('A Place Prepared', 'Jesus promised to prepare a place for his friends and to come back for them. Thomas asked the question the rest were thinking.', 'What question do you want to ask Jesus about the way ahead?', { reference: 'John 14:1-14' }),
  L('A Peace the World Lacks', 'Peace, as Jesus gives it, does not depend on circumstances. He pairs the promise with the gift of the Spirit.', 'Where do you most need a peace that does not depend on circumstances?',
    { reference: 'John 14:26-27', excerpt: JN('John 14:26-27', 14, 26, [
      'But the Comforter, which is the Holy Ghost, whom the Father will send in my name, he shall teach you all things, and bring all things to your remembrance, whatsoever I have said unto you.',
      'Peace I leave with you, my peace I give unto you: not as the world giveth, give I unto you. Let not your heart be troubled, neither let it be afraid.']),
      poll: P('Where do you feel peace most easily?', 'In nature', 'In prayer', 'With people', 'In silence') }),
  L('Standing Before Pilate', 'Pilate asked what truth was and did not wait for the answer. Jesus stood calm in front of the most powerful man in the room.', 'What do you do when the truth is inconvenient?', { reference: 'John 18:28-40' }),
  L('Overcoming the World', 'The last words of the farewell speech are an honest warning and a promise. Trouble is coming, and so is courage.', 'What trouble are you facing, and what would good cheer look like there?',
    { reference: 'John 16:32-33', excerpt: JN('John 16:32-33', 16, 32, [
      'Behold, the hour cometh, yea, is now come, that ye shall be scattered, every man to his own, and shall leave me alone: and yet I am not alone, because the Father is with me.',
      'These things I have spoken unto you, that in me ye might have peace. In the world ye shall have tribulation: but be of good cheer; I have overcome the world.']),
      poll: P('Which words steady you most?', 'I am not alone', 'In me ye might have peace', 'Be of good cheer', 'I have overcome') }),
  L('Thomas Sees and Believes', 'A doubting disciple asked to see, and Jesus came and showed him. The book closes with its reason for being written.', 'What have you read in this study that you most want to remember?', { reference: 'John 20:24-29' }),
]

export const STUDY_CONTENT: Record<string, LessonContent[]> = {
  'Foundations of Faith': FOUNDATIONS,
  'Walking Through John': JOHN,
}

/** The lessons of a study, in order; throws when no content is committed for `programName`. */
export function studyLessons(programName: string): LessonContent[] {
  const lessons = STUDY_CONTENT[programName]
  if (!lessons) throw new Error(`No study content for "${programName}"`)
  return lessons
}
