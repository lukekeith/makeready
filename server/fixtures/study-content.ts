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

/** An excerpt labelled from its own verses: V('Luke', 42, 10, 36, ...verses) is "Luke 10:36-37" when given two. */
const V = (name: string, book: number, chapter: number, start: number, ...verses: string[]): LessonExcerpt =>
  X(`${name} ${chapter}:${start}${verses.length > 1 ? `-${start + verses.length - 1}` : ''}`, book, chapter, start, verses)
const inBook = (name: string, book: number) => (chapter: number, start: number, ...verses: string[]) => V(name, book, chapter, start, ...verses)

const MT = inBook('Matthew', 40)
const SERMON: LessonContent[] = [
  L('Blessed Are the Humble', 'The hill begins with a surprise: the blessed ones are the poor, the mourning and the meek. Jesus starts where we usually feel least qualified.', 'Where do you feel poor or empty right now, and can you bring that to Jesus?',
    { reference: 'Matthew 5:3-12', excerpt: MT(5, 3, 'Blessed are the poor in spirit: for theirs is the kingdom of heaven.', 'Blessed are they that mourn: for they shall be comforted.') }),
  L('Salt and Light', 'Salt does its work by being mixed in, and light by being set up high. Jesus says his people are both, simply by being who they are among others.', 'Where are you placed to season or brighten something this week?', { reference: 'Matthew 5:13-16' }),
  L('Fulfilling the Law', 'Jesus did not come to throw out what God had spoken. He came to complete it, and then he asked for a righteousness that goes deeper than rule-keeping.', 'Which command have you treated as a box to tick rather than a path to follow?',
    { reference: 'Matthew 5:17-20', excerpt: MT(5, 17, 'Think not that I am come to destroy the law, or the prophets: I am not come to destroy, but to fulfil.'),
      poll: P('How do you tend to treat God\'s commands?', 'As a checklist', 'As wise guidance', 'As a heavy weight', 'As a gift') }),
  L('Anger and Reconciling', 'Murder begins in the heart long before it reaches the hands. Jesus says to go and make peace first, even before you worship.', 'Who do you need to make peace with before anything else?', { reference: 'Matthew 5:21-26' }),
  L('Loving Your Enemies', 'Anyone can love those who love them back. Jesus asks his followers to pray for the very people who work against them.', 'Who is the hardest person for you to pray for, and what would you ask?',
    { reference: 'Matthew 5:43-48', excerpt: MT(5, 44, 'But I say unto you, Love your enemies, bless them that curse you, do good to them that hate you, and pray for them which despitefully use you, and persecute you;'),
      poll: P('Which step feels most doable this week?', 'Pray for them', 'Speak kindly of them', 'Do them a good turn', 'Let go of a grudge') }),
  L('Giving in Secret', 'Generosity done for applause is already paid in full. The Father who sees what is hidden is the audience that matters.', 'What is one thing you could give quietly this week?', { reference: 'Matthew 6:1-4' }),
  L('Praying Without Show', 'Prayer is not a performance, and it is not measured by length. Jesus invites us into a private room and a plain conversation.', 'What would a plain, unhurried prayer from you sound like?',
    { reference: 'Matthew 6:5-15', excerpt: MT(6, 7, 'But when ye pray, use not vain repetitions, as the heathen do: for they think that they shall be heard for their much speaking.') }),
  L('Treasure That Lasts', 'What we store up shows us what we love. Jesus asks us to invest in what moth, rust and thieves cannot reach.', 'What are you storing up, and where would you like your heart to be?', { reference: 'Matthew 6:19-24' }),
  L('Considering the Lilies', 'Worry adds nothing to a life, and the flowers of the field are dressed without effort. Jesus points at ordinary things to teach trust.', 'What is the worry you most need to hand over, and what ordinary sight could remind you?',
    { reference: 'Matthew 6:25-34', excerpt: MT(6, 28, 'And why take ye thought for raiment? Consider the lilies of the field, how they grow; they toil not, neither do they spin:', 'And yet I say unto you, That even Solomon in all his glory was not arrayed like one of these.'),
      poll: P('What do you worry about most?', 'Money', 'Health', 'Family', 'The future') }),
  L('Judging Others Gently', 'We measure others with a stricter ruler than our own. Jesus asks us to deal with the plank in our own eye first.', 'Where have you been quick to judge someone lately?', { reference: 'Matthew 7:1-6' }),
  L('Ask, Seek, Knock', 'The Father is not stingy or hard to reach. Jesus pictures prayer as persistent asking from a child who is sure of a good answer.', 'What have you been hesitating to ask for?',
    { reference: 'Matthew 7:7-12', excerpt: MT(7, 7, 'Ask, and it shall be given you; seek, and ye shall find; knock, and it shall be opened unto you:', 'For every one that asketh receiveth; and he that seeketh findeth; and to him that knocketh it shall be opened.'),
      poll: P('Which do you do most easily?', 'Ask', 'Seek', 'Knock', 'Wait') }),
  L('The Narrow Way', 'The easy road is crowded and the hard one is quiet. Jesus invites a smaller, truer path that leads to life.', 'What choice in front of you is the narrow one?', { reference: 'Matthew 7:13-14' }),
  L('Known by Fruit', 'Trees are known by what they bear, not by what they say about themselves. A life shows what is rooted underneath.', 'What fruit is growing in your life right now?',
    { reference: 'Matthew 7:15-23', excerpt: MT(7, 20, 'Wherefore by their fruits ye shall know them.') }),
  L('Building on the Rock', 'Two builders faced the same storm, and only one house stood. Hearing the words of Jesus is not enough; the foundation is doing them.', 'What is one thing you have heard that you can put into practice today?', { reference: 'Matthew 7:24-29' }),
]

const PS = inBook('Psalm', 19)
const ASCENT: LessonContent[] = [
  L('Cry in Distress', 'The songs of ascent begin with a cry from far away from home. Pilgrims started the climb honest about where they were.', 'What distress would you name before God today?',
    { reference: 'Psalm 120', excerpt: PS(120, 1, 'In my distress I cried unto the LORD, and he heard me.') }),
  L('Eyes to the Hills', 'The traveller looks up at the hills and asks where help comes from. The answer is the maker of the hills, who never sleeps.', 'Where do you tend to look first when you need help?', { reference: 'Psalm 121' }),
  L('Glad to Go Up', 'Joy rises when a friend says, Let us go. This psalm remembers the happiness of walking toward worship together.', 'Who invites you into worship, and who could you invite?',
    { reference: 'Psalm 122', excerpt: PS(122, 1, 'I was glad when they said unto me, Let us go into the house of the LORD.'),
      poll: P('When are you most glad to worship?', 'With a crowd', 'With a few friends', 'Alone', 'Outdoors') }),
  L('Eyes on the Master', 'Servants watch their master\'s hand to see what he wants. The psalmist looks to God the same way, tired of scorn and asking for mercy.', 'What is your habit when you need mercy: to look up or to look around?', { reference: 'Psalm 123' }),
  L('Our Help Is Near', 'The pilgrims remember how close they came to being swallowed up. Their rescue was the Lord, and they say so plainly.', 'What rescue do you most want to remember?',
    { reference: 'Psalm 124', excerpt: PS(124, 8, 'Our help is in the name of the LORD, who made heaven and earth.'),
      poll: P('Where has help come from lately?', 'A friend', 'A change in circumstances', 'Prayer', 'Unexpectedly') }),
  L('Mountains Around Us', 'As hills surround Jerusalem, the Lord surrounds his people. The picture is of steady protection, now and always.', 'Where do you need to feel surrounded by something steady?', { reference: 'Psalm 125' }),
  L('Sowing in Tears', 'The harvest does not erase the tears of the planting. This psalm promises joy to those who keep carrying seed through hard seasons.', 'What are you sowing in tears that you hope will grow?',
    { reference: 'Psalm 126', excerpt: PS(126, 5, 'They that sow in tears shall reap in joy.', 'He that goeth forth and weepeth, bearing precious seed, shall doubtless come again with rejoicing, bringing his sheaves with him.') }),
  L('Unless the Lord Builds', 'Early rising and late work cannot secure a house the Lord is not building. Rest itself is a kind of trust.', 'What are you building by your own strain that you could offer back?', { reference: 'Psalm 127' }),
  L('A Table of Blessing', 'The blessed life in this psalm is simple: walking with God, eating the work of your hands, a full table. Blessing grows in ordinary rooms.', 'What ordinary part of your life is a blessing you overlook?',
    { reference: 'Psalm 128', excerpt: PS(128, 1, 'Blessed is every one that feareth the LORD; that walketh in his ways.'),
      poll: P('Where do you feel most blessed?', 'Home', 'Work', 'Church', 'Friendships') }),
  L('Afflicted but Not Beaten', 'Many times they have attacked me from my youth, the pilgrims sing, yet they have not prevailed. Survival becomes a song.', 'What have you come through that you can now sing about?', { reference: 'Psalm 129' }),
  L('Out of the Depths', 'From the lowest place the psalmist calls to the Lord and then waits, more than watchmen wait for morning. Hope is patient.', 'What would it look like to wait for God as a watchman waits for dawn?',
    { reference: 'Psalm 130', excerpt: PS(130, 1, 'Out of the depths have I cried unto thee, O LORD.', 'Lord, hear my voice: let thine ears be attentive to the voice of my supplications.'),
      poll: P('What helps you wait?', 'Prayer', 'Scripture', 'A friend', 'Music') }),
  L('A Quiet Soul', 'Like a weaned child resting against its mother, the psalmist has calmed his soul. He stopped reaching for what is too great for him.', 'What are you reaching for that is too much for you to carry?', { reference: 'Psalm 131' }),
  L('A Home for God', 'David could not rest until he found a place for the Lord. The psalm looks forward to God choosing to dwell among his people.', 'What place could you make in your life for God to dwell?',
    { reference: 'Psalm 132', excerpt: PS(132, 13, 'For the LORD hath chosen Zion; he hath desired it for his habitation.') }),
  L('Unity Like Oil', 'Brothers living together in peace are compared to oil running down and dew falling on a mountain. Unity is refreshing, not forced.', 'Where could you help people live in peace this week?', { reference: 'Psalm 133' }),
  L('Bless the Lord by Night', 'The last song of the climb is for the night shift, the ones still serving after dark. The pilgrims leave with a blessing.', 'What would it look like to end your day with blessing God?',
    { reference: 'Psalm 134', excerpt: PS(134, 1, 'Behold, bless ye the LORD, all ye servants of the LORD, which by night stand in the house of the LORD.', 'Lift up your hands in the sanctuary, and bless the LORD.'),
      poll: P('How do you end your day?', 'In prayer', 'With a screen', 'Reading', 'Falling asleep') }),
]

const AC = inBook('Acts', 44)
const ACTS: LessonContent[] = [
  L('Waiting for the Promise', 'The risen Jesus told his friends to wait, and then to be his witnesses. The church began with a pause before it began to move.', 'What is God asking you to wait for before you act?',
    { reference: 'Acts 1', excerpt: AC(1, 8, 'But ye shall receive power, after that the Holy Ghost is come upon you: and ye shall be witnesses unto me both in Jerusalem, and in all Judaea, and in Samaria, and unto the uttermost part of the earth.') }),
  L('Pentecost Fire', 'Wind, flame and many languages marked the Spirit\'s arrival. Everyone in the crowd heard the good news in their own tongue.', 'How does God speak to you in a way you understand?', { reference: 'Acts 2' }),
  L('Walking and Leaping', 'Peter had no money for a beggar, but he had the name of Jesus. The man went into the temple walking and praising.', 'What do you have to give that is better than silver?',
    { reference: 'Acts 3', excerpt: AC(3, 6, 'Then Peter said, Silver and gold have I none; but such as I have give I thee: In the name of Jesus Christ of Nazareth rise up and walk.'),
      poll: P('What can you offer others most easily?', 'Time', 'Encouragement', 'Prayer', 'Practical help') }),
  L('Boldness Before Rulers', 'Ordinary fishermen stood before the council and spoke plainly. The leaders noticed they had been with Jesus.', 'When did you last speak up when it was uncomfortable?', { reference: 'Acts 4' }),
  L('Obey God First', 'Told to stop speaking, the apostles said they must follow God. Courage here is quiet and stubborn, not loud.', 'Where might loyalty to God cost you something?',
    { reference: 'Acts 5', excerpt: AC(5, 29, 'Then Peter and the other apostles answered and said, We ought to obey God rather than men.'),
      poll: P('What makes obeying God hardest?', 'Fear of others', 'Comfort', 'Doubt', 'Habit') }),
  L('Seven Servants Chosen', 'When widows were overlooked, the church appointed seven to serve. Meeting practical needs became part of the mission.', 'What unnoticed need around you could you meet?', { reference: 'Acts 6' }),
  L('Stephen\'s Last Words', 'Stephen was stoned for telling the story honestly, and he died forgiving. He looked up and saw Jesus standing.', 'Who do you need to forgive the way Stephen did?',
    { reference: 'Acts 7', excerpt: AC(7, 59, 'And they stoned Stephen, calling upon God, and saying, Lord Jesus, receive my spirit.', 'And he kneeled down, and cried with a loud voice, Lord, lay not this sin to their charge. And when he had said this, he fell asleep.') }),
  L('Philip and the Ethiopian', 'Philip ran alongside a chariot and asked a stranger what he was reading. The good news began with a good question.', 'What question could open a conversation with someone you meet?', { reference: 'Acts 8' }),
  L('Saul Meets Jesus', 'The church\'s fiercest opponent was stopped on the road by a light. The one he persecuted spoke his name.', 'When did you first sense Jesus calling your name?',
    { reference: 'Acts 9', excerpt: AC(9, 4, 'And he fell to the earth, and heard a voice saying unto him, Saul, Saul, why persecutest thou me?', 'And he said, Who art thou, Lord? And the Lord said, I am Jesus whom thou persecutest: it is hard for thee to kick against the pricks.'),
      poll: P('Which part of Saul\'s story speaks to you?', 'The sudden light', 'The blindness', 'Ananias\' welcome', 'The new name') }),
  L('Peter and Cornelius', 'A vision on a rooftop taught Peter that no one is unclean to God. The gospel crossed a line he had never crossed.', 'What line has God been asking you to cross?', { reference: 'Acts 10' }),
  L('Called Christians', 'In Antioch the believers were first given a name that stuck. A mixed, gathered community taught and grew together for a year.', 'What would people call your group if they watched your life together?',
    { reference: 'Acts 11:19-26', excerpt: AC(11, 26, 'And when he had found him, he brought him unto Antioch. And it came to pass, that a whole year they assembled themselves with the church, and taught much people. And the disciples were called Christians first in Antioch.'),
      poll: P('What holds your community together?', 'Shared meals', 'Prayer', 'Teaching', 'Service') }),
  L('Prayer Behind Bars', 'While Peter slept in chains the church prayed, and when he knocked at their door they could hardly believe it.', 'What prayer have you stopped expecting to be answered?', { reference: 'Acts 12' }),
  L('Sent Out', 'In the middle of worship and fasting, the Spirit set two men apart. The church laid hands on them and let them go.', 'What might God be setting you apart to do?',
    { reference: 'Acts 13', excerpt: AC(13, 2, 'As they ministered to the Lord, and fasted, the Holy Ghost said, Separate me Barnabas and Saul for the work whereunto I have called them.') }),
  L('Strengthening the Souls', 'Paul and Barnabas went back through the cities they had visited to encourage the new believers. Follow-up was part of the work.', 'Who could use a return visit or a note of encouragement?', { reference: 'Acts 14' }),
  L('The Council Decides', 'The first church argument was settled by listening, remembering and writing a short, kind letter. Burdens were kept light.', 'What unnecessary burden might you be putting on someone?',
    { reference: 'Acts 15', excerpt: AC(15, 28, 'For it seemed good to the Holy Ghost, and to us, to lay upon you no greater burden than these necessary things;'),
      poll: P('How do you settle disagreements?', 'Talk it through', 'Avoid it', 'Pray first', 'Ask a mentor') }),
  L('Midnight Songs', 'Beaten and locked in the inner cell, Paul and Silas sang at midnight. An earthquake opened the doors and a jailer asked how to be saved.', 'What song could you sing in a dark hour?', { reference: 'Acts 16' }),
  L('Athens and the Unknown God', 'Paul found an altar to an unknown god and began there. He spoke to the city in terms it already knew.', 'What do the people around you already believe that you could start from?',
    { reference: 'Acts 17:16-34', excerpt: AC(17, 28, 'For in him we live, and move, and have our being; as certain also of your own poets have said, For we are also his offspring.'),
      poll: P('What helps you talk about faith?', 'Common ground', 'A story', 'A question', 'Listening first') }),
  L('Tentmakers Together', 'In Corinth Paul worked alongside Aquila and Priscilla, making tents. Ordinary work and shared roofs carried the gospel along.', 'How could your daily work open a door to someone?', { reference: 'Acts 18' }),
  L('Ephesus Shaken', 'In Ephesus the word spread so far that the idol trade felt it. Changed lives had an economic effect no one planned.', 'What has changed in your habits since you began to follow Jesus?',
    { reference: 'Acts 19', excerpt: AC(19, 20, 'So mightily grew the word of God and prevailed.') }),
  L('Farewell at Miletus', 'Paul gathered the elders and reminded them how he had lived among them. There were tears, an embrace, and a charge to keep watch.', 'Who could you leave with a word of blessing?', { reference: 'Acts 20' }),
  L('Ready to Go', 'Friends begged Paul not to go to Jerusalem, and he said he was ready for whatever came. Their final response was, The will of the Lord be done.', 'What are you ready to do even though it could cost you?',
    { reference: 'Acts 21', excerpt: AC(21, 13, 'Then Paul answered, What mean ye to weep and to break mine heart? for I am ready not to be bound only, but also to die at Jerusalem for the name of the Lord Jesus.'),
      poll: P('What do you need to be ready?', 'Courage', 'Clarity', 'Support', 'Rest') }),
  L('Paul Tells His Story', 'Arrested in the temple courts, Paul asked to speak and told how Jesus found him. His best defence was his own testimony.', 'How would you tell your story in two minutes?', { reference: 'Acts 22' }),
  L('Take Courage', 'After a night of danger and doubt, the Lord stood by Paul and told him to be of good cheer. Rome was still ahead.', 'When did you last feel the Lord standing near you in a hard moment?',
    { reference: 'Acts 23', excerpt: AC(23, 11, 'And the night following the Lord stood by him, and said, Be of good cheer, Paul: for as thou hast testified of me in Jerusalem, so must thou bear witness also at Rome.'),
      poll: P('Where do you most need courage?', 'At work', 'At home', 'With friends', 'In decisions') }),
  L('Before Governor Felix', 'Paul answered the charges calmly and then spoke about faith, self-control and judgment. Felix grew afraid and sent him away.', 'What truth have you put off because it felt too close?', { reference: 'Acts 24' }),
  L('Appeal to Caesar', 'Stalled by politics, Paul used the rights he held and appealed to Caesar. Faith and good sense work side by side.', 'What practical step could you take along with your prayers?',
    { reference: 'Acts 25', excerpt: AC(25, 12, 'Then Festus, when he had conferred with the council, answered, Hast thou appealed unto Caesar? unto Caesar shalt thou go.') }),
  L('Almost Persuaded', 'King Agrippa listened to Paul and said he had nearly been convinced. Paul wished everyone who heard might become as he was, apart from his chains.', 'What keeps you from going all the way with what you believe?', { reference: 'Acts 26' }),
  L('Storm at Sea', 'For fourteen days the ship was battered and no one could see the sun. Paul told the crew an angel had promised that none would be lost.', 'What storm are you in, and what promise are you holding?',
    { reference: 'Acts 27', excerpt: AC(27, 25, 'Wherefore, sirs, be of good cheer: for I believe God, that it shall be even as it was told me.'),
      poll: P('What gets you through a storm?', 'A promise', 'Companions', 'Action', 'Silence') }),
  L('Rome at Last', 'Paul reached Rome in chains, and he spent two years welcoming everyone who came to him. The book ends mid-story, still going.', 'Where is your story still going, and what is your next page?', { reference: 'Acts 28:30-31' }),
]

const PRAYER: LessonContent[] = [
  L('Why We Pray', 'Prayer is not a tool for getting things but a way of being with someone who is already near. Start from the truth that you are heard.', 'What gets in the way of believing that God is near when you pray?',
    { reference: 'Psalm 145:18', excerpt: V('Psalm', 19, 145, 18, 'The LORD is nigh unto all them that call upon him, to all that call upon him in truth.') }),
  L('Talking Like a Friend', 'You do not need special words. Speak to God as you would to a trusted friend: plainly, with pauses, and without performing.', 'Write a short prayer in the plainest words you have.'),
  L('The Persistent Widow', 'A widow wore down an unjust judge by coming back every day. Jesus uses her to show that his people should keep praying and not lose heart.', 'What request have you stopped bringing because it has taken so long?',
    { reference: 'Luke 18:1', excerpt: V('Luke', 42, 18, 1, 'And he spake a parable unto them to this end, that men ought always to pray, and not to faint;'),
      poll: P('What makes you stop praying about something?', 'It feels unanswered', 'It feels selfish', 'I forget', 'I get discouraged') }),
  L('Praying Alone', 'Jesus often slipped away to quiet places to pray. A set apart time and spot makes room for you to hear as well as speak.', 'Where and when could you set aside ten quiet minutes?'),
  L('Prayer Without Ceasing', 'Paul describes a life that keeps praying in the background, between tasks. Gratitude and joy keep the line open.', 'What small moment in your day could become a short prayer?',
    { reference: '1 Thessalonians 5:16-18', excerpt: V('1 Thessalonians', 52, 5, 16, 'Rejoice evermore.', 'Pray without ceasing.', 'In every thing give thanks: for this is the will of God in Christ Jesus concerning you.'),
      poll: P('When do you pray most naturally?', 'In the morning', 'While driving', 'At night', 'In a crisis') }),
  L('When Words Fail', 'Sometimes grief or confusion leaves nothing to say. The Spirit prays with us when we cannot put it into words, and silence is also a prayer.', 'What are you carrying that you have no words for?'),
  L('Confession and Cleansing', 'Telling God the truth about our failures is not a way to earn forgiveness. It is how we receive what is already offered.', 'What do you need to say plainly to God today?',
    { reference: '1 John 1:9', excerpt: V('1 John', 62, 1, 9, 'If we confess our sins, he is faithful and just to forgive us our sins, and to cleanse us from all unrighteousness.') }),
  L('Praying for Others', 'Standing in the gap for another person is among the kindest things we can do. Name the person, and keep it simple.', 'Whose name will you bring before God this week?'),
  L('Praying With Expectation', 'Jesus told his friends to pray believing they would receive. Expectation is not a demand but a way of showing trust.', 'What would you ask if you truly believed God was listening?',
    { reference: 'Mark 11:24', excerpt: V('Mark', 41, 11, 24, 'Therefore I say unto you, What things soever ye desire, when ye pray, believe that ye receive them, and ye shall have them.'),
      poll: P('How expectant is your prayer life?', 'Very', 'Somewhat', 'Rarely', 'I am not sure') }),
  L('Waiting on an Answer', 'Long silences are among the hardest parts of prayer. Waiting is not wasted; it is part of how we are shaped.', 'What are you waiting on, and how do you handle the wait?'),
  L('When God Says Wait', 'The psalmist tells himself to wait and to be courageous, twice. Patience in prayer is strength, not passivity.', 'What would courage look like while you wait?',
    { reference: 'Psalm 27:14', excerpt: V('Psalm', 19, 27, 14, 'Wait on the LORD: be of good courage, and he shall strengthen thine heart: wait, I say, on the LORD.'),
      poll: P('How do you wait best?', 'With a plan', 'With a friend', 'With busyness', 'With stillness') }),
  L('Fasting and Prayer', 'Going without food is a way of telling the body that something matters more. It pairs hunger with attention to God.', 'What could you set aside for a time in order to pray?'),
  L('Praying in Jesus\' Name', 'To ask in his name is to ask in line with who he is. The aim is that the Father be honoured through the answer.', 'How would your requests change if you asked in line with his character?',
    { reference: 'John 14:13', excerpt: V('John', 43, 14, 13, 'And whatsoever ye shall ask in my name, that will I do, that the Father may be glorified in the Son.') }),
  L('Prayer in Hard Times', 'The Psalms show people praying when everything is going wrong. Honest complaint belongs in prayer too.', 'What would you say to God if you were completely honest?'),
  L('The Garden Prayer', 'On the last night Jesus prayed the hardest prayer of all, asking for another way and then yielding. Surrender follows honest asking.', 'What do you need to say to God and then release?',
    { reference: 'Luke 22:42', excerpt: V('Luke', 42, 22, 42, 'Saying, Father, if thou be willing, remove this cup from me: nevertheless not my will, but thine, be done.'),
      poll: P('Which half of this prayer is harder for you?', 'Asking honestly', 'Yielding the answer', 'Both equally', 'Neither') }),
  L('Praying With Others', 'Praying together shares the weight and multiplies the faith. A friend\'s simple Amen can carry more than we expect.', 'Who could you invite to pray with you regularly?'),
  L('A Prayer of Thanks', 'Thanksgiving is the doorway into worship. Start by naming what you already have, even small things.', 'List five things you are thankful for today.',
    { reference: 'Psalm 100:4', excerpt: V('Psalm', 19, 100, 4, 'Enter into his gates with thanksgiving, and into his courts with praise: be thankful unto him, and bless his name.'),
      poll: P('What are you most thankful for?', 'People', 'Provision', 'Health', 'Hope') }),
  L('Listening in Silence', 'Prayer is a conversation, and part of a conversation is listening. Sit quietly for a few minutes and let the noise settle.', 'What did you notice when you were quiet?'),
  L('The Prayer of Faith', 'James ties prayer to honesty and healing, and he says the earnest prayer of a righteous person accomplishes much.', 'Who could you confess to and pray with?',
    { reference: 'James 5:16', excerpt: V('James', 59, 5, 16, 'Confess your faults one to another, and pray one for another, that ye may be healed. The effectual fervent prayer of a righteous man availeth much.') }),
  L('Praying for Leaders', 'Scripture asks us to pray for those in authority, including those we did not choose. Prayer changes how we hold our frustration.', 'What leader will you pray for by name this week?'),
  L('Keep Praying', 'Paul tells the church to continue in prayer, staying alert and thankful. The habit matters more than any single answer.', 'What is one rhythm of prayer you will keep going?',
    { reference: 'Colossians 4:2', excerpt: V('Colossians', 51, 4, 2, 'Continue in prayer, and watch in the same with thanksgiving;'),
      poll: P('What will help you keep praying?', 'A set time', 'A reminder', 'A prayer partner', 'A journal') }),
]

const PARABLES: LessonContent[] = [
  L('The Sower and the Soils', 'The same seed lands on a path, on rock, among thorns and on good ground. Jesus asks what kind of soil our hearts have become.', 'Which soil is closest to where you are right now?',
    { reference: 'Matthew 13:8', excerpt: V('Matthew', 40, 13, 8, 'But other fell into good ground, and brought forth fruit, some an hundredfold, some sixtyfold, some thirtyfold.') }),
  L('The Mustard Seed', 'The smallest seed becomes a tree large enough for birds to nest in. Jesus describes a kingdom that starts quietly and grows beyond expectation.', 'What small beginning are you tempted to despise?'),
  L('The Good Samaritan', 'A man was left half dead, and the person who stopped was the one least expected. Jesus turns the question from who is my neighbour to who acts like one.', 'Who is the neighbour right in front of you today?',
    { reference: 'Luke 10:36-37', excerpt: V('Luke', 42, 10, 36, 'Which now of these three, thinkest thou, was neighbour unto him that fell among the thieves?', 'And he said, He that shewed mercy on him. Then said Jesus unto him, Go, and do thou likewise.'),
      poll: P('What usually stops you from helping?', 'Time', 'Fear', 'Not noticing', 'Not knowing how') }),
  L('The Lost Sheep', 'A shepherd leaves ninety-nine to find the one that wandered. The one counts, and so do you.', 'When have you been the one who was found?'),
  L('The Lost Coin', 'A woman sweeps the whole house until the coin is found, then calls her friends to celebrate. Heaven rejoices over each one who returns.', 'Who do you hope will come home, and how can you celebrate those who do?',
    { reference: 'Luke 15:10', excerpt: V('Luke', 42, 15, 10, 'Likewise, I say unto you, there is joy in the presence of the angels of God over one sinner that repenteth.'),
      poll: P('How does this picture of God land with you?', 'It surprises me', 'It comforts me', 'It humbles me', 'It is hard to believe') }),
  L('The Son Who Came Home', 'A younger son spent everything and was met on the road by a running father. The elder brother stayed outside, resentful.', 'Are you more like the younger son or the elder brother today?'),
  L('The Unforgiving Servant', 'A man forgiven a huge debt would not forgive a small one. Jesus answers Peter\'s question about how many times by stretching it past counting.', 'What small debt are you holding against someone?',
    { reference: 'Matthew 18:21-22', excerpt: V('Matthew', 40, 18, 21, 'Then came Peter to him, and said, Lord, how oft shall my brother sin against me, and I forgive him? till seven times?', 'Jesus saith unto him, I say not unto thee, Until seven times: but, Until seventy times seven.') }),
  L('The Rich Fool', 'A farmer built bigger barns and planned a long retirement, and that very night his life was asked of him. Wealth is a poor hiding place.', 'What are you counting on that could not last?'),
  L('The Talents Entrusted', 'A master gave his servants money to invest, and he praised those who put it to work. Fear buried the last servant\'s gift.', 'What have you been given that you are tempted to bury?',
    { reference: 'Matthew 25:14-30', excerpt: V('Matthew', 40, 25, 21, 'His lord said unto him, Well done, good and faithful servant: thou hast been faithful over a few things, I will make thee ruler over many things: enter thou into the joy of thy lord.'),
      poll: P('What gift do you most need to use?', 'Time', 'Skill', 'Money', 'Friendship') }),
  L('The Ten Bridesmaids', 'Five carried extra oil and five did not, and the bridegroom came at midnight. Readiness cannot be borrowed at the last minute.', 'What will you do today to keep your flame supplied?'),
  L('The Pharisee and the Tax Collector', 'Two men went to pray: one listed his virtues and the other would not look up. Jesus says the humble one went home right with God.', 'Which prayer sounds more like yours lately?',
    { reference: 'Luke 18:9-14', excerpt: V('Luke', 42, 18, 13, 'And the publican, standing afar off, would not lift up so much as his eyes unto heaven, but smote upon his breast, saying, God be merciful to me a sinner.'),
      poll: P('How easy is it for you to be honest in prayer?', 'Easy', 'Hard at first', 'Very hard', 'Depends on the day') }),
  L('The Great Banquet', 'Invited guests made excuses, so the host sent for the poor and the lame. The table is full because the invitation is wide.', 'What excuse do you give when you are invited closer?'),
  L('The Hidden Treasure', 'A man found treasure in a field and joyfully sold everything to buy it. The kingdom is worth more than all we hold.', 'What would you be willing to give up to hold the treasure?',
    { reference: 'Matthew 13:44', excerpt: V('Matthew', 40, 13, 44, 'Again, the kingdom of heaven is like unto treasure hid in a field; the which when a man hath found, he hideth, and for joy thereof goeth and selleth all that he hath, and buyeth that field.') }),
  L('Workers in the Vineyard', 'Workers hired at dawn and at dusk all received the same wage, and the early ones grumbled. Generosity looks unfair to those who count.', 'Where do you find yourself keeping score?'),
  L('The Sheep and the Goats', 'At the end the King praises those who fed, welcomed and visited, and says that serving the least was serving him.', 'Who among the least could you serve this week?',
    { reference: 'Matthew 25:31-46', excerpt: V('Matthew', 40, 25, 40, 'And the King shall answer and say unto them, Verily I say unto you, Inasmuch as ye have done it unto one of the least of these my brethren, ye have done it unto me.'),
      poll: P('Which act feels most natural to you?', 'Feeding the hungry', 'Welcoming a stranger', 'Visiting the lonely', 'Giving clothes') }),
  L('The Barren Fig Tree', 'A gardener asked for one more year to dig around a tree that bore no fruit. Patience is given so that change has time.', 'What would you do with one more year of tending?'),
  L('The Growing Seed', 'A man scatters seed and goes about his life, and the earth does the work on its own. We plant and trust the growth to God.', 'What have you planted that you now need to trust to grow?',
    { reference: 'Mark 4:26-29', excerpt: V('Mark', 41, 4, 28, 'For the earth bringeth forth fruit of herself; first the blade, then the ear, after that the full corn in the ear.'),
      poll: P('How patient are you with slow growth?', 'Very patient', 'Getting there', 'Not at all', 'It depends') }),
  L('The Wicked Tenants', 'Tenants refused to give the owner his share and even killed his son. The parable shows how patiently God sends, and what rejecting him costs.', 'What are you holding back that belongs to him?'),
]

const GN = inBook('Genesis', 1)
const GENESIS: LessonContent[] = [
  L('In the Beginning', 'The Bible opens with God speaking and the world answering. Before anything else, there is a creator who calls things good.', 'What do you notice when you look at creation as a gift?',
    { reference: 'Genesis 1', excerpt: GN(1, 1, 'In the beginning God created the heaven and the earth.') }),
  L('A Garden and a Rest', 'God planted a garden, shaped a man and set a day apart. Work and rest were both part of the original design.', 'What would it mean to treat rest as part of your work?', { reference: 'Genesis 2' }),
  L('Where Are You?', 'After the first failure, the Lord came walking in the garden and asked a question. He did not need the answer, but the man needed to give it.', 'What do you tend to hide from God?',
    { reference: 'Genesis 3', excerpt: GN(3, 9, 'And the LORD God called unto Adam, and said unto him, Where art thou?'),
      poll: P('When you fail, what do you usually do?', 'Hide', 'Explain it away', 'Blame', 'Come clean') }),
  L('Cain and Abel', 'Jealousy grew into violence, and God warned Cain that sin was crouching at the door. Anger left unchecked becomes something worse.', 'What feeling do you need to master before it masters you?', { reference: 'Genesis 4' }),
  L('The Flood Ends', 'After months on the water, the earth dried and God made a promise about the seasons. Ordinary rhythms are held by his faithfulness.', 'Where do you see the steady rhythms God keeps?',
    { reference: 'Genesis 8', excerpt: GN(8, 22, 'While the earth remaineth, seedtime and harvest, and cold and heat, and summer and winter, and day and night shall not cease.'),
      poll: P('Which season do you love most?', 'Spring', 'Summer', 'Autumn', 'Winter') }),
  L('The Rainbow Promise', 'God set a bow in the clouds as a sign that he would never again flood the earth. A promise can be seen and not only heard.', 'What sign reminds you that God keeps his word?', { reference: 'Genesis 9' }),
  L('The Tower of Babel', 'The people built a tower to make a name for themselves. God scattered them, and the story warns about pride that wants to reach heaven alone.', 'What are you building to make yourself secure?',
    { reference: 'Genesis 11', excerpt: GN(11, 4, 'And they said, Go to, let us build us a city and a tower, whose top may reach unto heaven; and let us make us a name, lest we be scattered abroad upon the face of the whole earth.') }),
  L('Abram Is Called', 'God told a man in his seventies to leave his home for a land he had not seen. The call came with a promise of blessing for all families.', 'What might God be asking you to leave behind?', { reference: 'Genesis 12' }),
  L('Abram Believes', 'Abram looked at the stars and was told his descendants would be as many. He believed, and that trust was counted as righteousness.', 'What promise are you finding hard to believe?',
    { reference: 'Genesis 15', excerpt: GN(15, 6, 'And he believed in the LORD; and he counted it to him for righteousness.'),
      poll: P('What helps you believe a promise?', 'Remembering the past', 'Reading Scripture', 'A friend\'s story', 'Quiet') }),
  L('Hagar Is Seen', 'A servant fled into the wilderness and met the God who sees. She gave him a name no one else in Scripture does.', 'When have you felt seen by God in a lonely place?', { reference: 'Genesis 16' }),
  L('Sarah Laughs', 'Hearing that she would have a child, Sarah laughed behind the tent door. The Lord\'s answer was a question about what is too hard for him.', 'What seems too hard for God in your life?',
    { reference: 'Genesis 18:1-15', excerpt: GN(18, 14, 'Is any thing too hard for the LORD? At the set time I will return unto thee, according to the time of life, and Sarah shall have a son.'),
      poll: P('How do you respond to impossible promises?', 'I laugh', 'I hope quietly', 'I argue', 'I wait') }),
  L('Lot and the Cities', 'Lot pitched his tents toward Sodom and was eventually pulled out of it. Small compromises add up to large losses.', 'Where might you be drifting toward a place that will cost you?', { reference: 'Genesis 19' }),
  L('The Mountain of Moriah', 'Abraham was asked to offer Isaac, and he told his son that God would provide the lamb. The story ends with a ram caught in a thicket.', 'What do you hold most tightly that you could open your hand to?',
    { reference: 'Genesis 22', excerpt: GN(22, 8, 'And Abraham said, My son, God will provide himself a lamb for a burnt offering: so they went both of them together.') }),
  L('A Wife for Isaac', 'A servant prayed at a well and Rebekah came out before he finished. Guidance often looks like ordinary kindness at the right time.', 'How has God guided you through everyday events?', { reference: 'Genesis 24' }),
  L('Two Brothers', 'Esau traded his birthright for a bowl of stew because he was hungry now. The story asks what we sell cheaply for a moment\'s relief.', 'What do you trade away for what is immediate?',
    { reference: 'Genesis 25:27-34', excerpt: GN(25, 34, 'Then Jacob gave Esau bread and pottage of lentiles; and he did eat and drink, and rose up, and went his way: thus Esau despised his birthright.'),
      poll: P('What tempts you to take the short route?', 'Comfort', 'Speed', 'Approval', 'Money') }),
  L('Jacob\'s Ladder', 'Fleeing from his brother, Jacob slept on a stone and saw angels going up and down. God was in the place and he did not know it.', 'Where has God met you when you were not looking?', { reference: 'Genesis 28' }),
  L('Wrestling With God', 'Jacob wrestled through the night and would not let go until he was blessed. He walked away with a new name and a limp.', 'What are you wrestling with that you refuse to give up?',
    { reference: 'Genesis 32', excerpt: GN(32, 28, 'And he said, Thy name shall be called no more Jacob, but Israel: for as a prince hast thou power with God and with men, and hast prevailed.'),
      poll: P('How do you wrestle with hard things?', 'Alone', 'In prayer', 'With a friend', 'I avoid them') }),
  L('Brothers Meet Again', 'Jacob feared the meeting, and Esau ran to embrace him. Years of dread dissolved in a single hug.', 'Is there a meeting you have dreaded that might turn out gentler than you fear?', { reference: 'Genesis 33' }),
  L('Joseph\'s Dreams', 'A favoured son shared his dreams and his brothers hated him for it. The story begins with envy and ends in rescue.', 'What dream do you hold that you might need to hold with humility?',
    { reference: 'Genesis 37', excerpt: GN(37, 5, 'And Joseph dreamed a dream, and he told it his brethren: and they hated him yet the more.') }),
  L('Faithful in a Foreign House', 'Sold to Egypt, Joseph served well and refused to betray his master. He ended up in prison for doing right.', 'What does faithfulness look like when no one rewards it?', { reference: 'Genesis 39' }),
  L('From Prison to Palace', 'Called from the dungeon to interpret Pharaoh\'s dream, Joseph gave credit to God. Pharaoh saw in him a man with the Spirit.', 'Whom might you credit more openly for the good in your life?',
    { reference: 'Genesis 41', excerpt: GN(41, 38, 'And Pharaoh said unto his servants, Can we find such a one as this is, a man in whom the Spirit of God is?'),
      poll: P('How do you handle recognition?', 'I enjoy it', 'I deflect it', 'I pass it on', 'I avoid it') }),
  L('Brothers Put to the Test', 'Joseph tested whether his brothers had changed by placing a cup in Benjamin\'s sack. Judah offered himself in the boy\'s place.', 'How has your own character been tested and changed?', { reference: 'Genesis 42-44' }),
  L('Joseph Reveals Himself', 'Overcome with emotion, Joseph told his brothers who he was and that God had sent him ahead to keep them alive.', 'What hurt in your past might God be using for good?',
    { reference: 'Genesis 45', excerpt: GN(45, 5, 'Now therefore be not grieved, nor angry with yourselves, that ye sold me hither: for God did send me before you to preserve life.'),
      poll: P('How do you look back on hard seasons?', 'With regret', 'With gratitude', 'With questions', 'With peace') }),
  L('God Meant It for Good', 'After their father died, the brothers feared revenge. Joseph wept and told them what was meant for evil had been turned for good.', 'Who do you need to reassure with kindness?', { reference: 'Genesis 50:15-21' }),
]

const JM = inBook('James', 59)
const JAMES: LessonContent[] = [
  L('Joy in Trials', 'James opens by asking us to count hard times as joy, because testing produces endurance. Trouble is a workshop, not a verdict.', 'What trial might be building something in you?',
    { reference: 'James 1:1-4', excerpt: JM(1, 2, 'My brethren, count it all joy when ye fall into divers temptations;', 'Knowing this, that the trying of your faith worketh patience.') }),
  L('Asking for Wisdom', 'Anyone who lacks wisdom may ask, and God gives without scolding. The one condition is that we ask without double-mindedness.', 'What decision do you need wisdom for today?', { reference: 'James 1:5-8' }),
  L('Doers of the Word', 'Looking in a mirror and walking away forgets what you saw. James wants the word to change what we do.', 'What have you heard that you have not yet done?',
    { reference: 'James 1:19-27', excerpt: JM(1, 22, 'But be ye doers of the word, and not hearers only, deceiving your own selves.'),
      poll: P('What helps you act on what you read?', 'A plan', 'A friend', 'A reminder', 'A deadline') }),
  L('No Favourites', 'A rich visitor gets the best seat and a poor one stands at the back. James calls that partiality a failure of love.', 'Whom do you treat as more important than others?', { reference: 'James 2:1-13' }),
  L('Faith That Works', 'Faith that never moves is not much of a faith. James says belief shows itself in what we do for people in need.', 'What action could show your faith this week?',
    { reference: 'James 2:14-26', excerpt: JM(2, 17, 'Even so faith, if it hath not works, is dead, being alone.'),
      poll: P('Where does your faith show up most?', 'In generosity', 'In speech', 'In patience', 'In service') }),
  L('Taming the Tongue', 'A small bit steers a horse and a small rudder turns a ship. The tongue is small too, and it sets the course of a life.', 'What words do you wish you could take back?', { reference: 'James 3:1-12' }),
  L('Wisdom From Above', 'James contrasts earthly cleverness with a wisdom that is pure, peaceable and ready to be corrected. Both show in how we act.', 'Which of these qualities would others say you show?',
    { reference: 'James 3:13-18', excerpt: JM(3, 17, 'But the wisdom that is from above is first pure, then peaceable, gentle, and easy to be intreated, full of mercy and good fruits, without partiality, and without hypocrisy.') }),
  L('Friends of the World', 'Quarrels come from desires fighting inside us. James calls us to humility and a single loyalty.', 'What desire is stirring up conflict for you?', { reference: 'James 4:1-6' }),
  L('Drawing Near to God', 'The promise is simple: come close and he comes close. James pairs it with cleansing and honest sorrow.', 'What would drawing near look like today?',
    { reference: 'James 4:7-10', excerpt: JM(4, 8, 'Draw nigh to God, and he will draw nigh to you.'),
      poll: P('What draws you nearest to God?', 'Quiet', 'Music', 'Scripture', 'Others') }),
  L('Planning Humbly', 'We make plans for next year as if we control it. James reminds us life is a mist, and says to hold our plans loosely.', 'What plan could you hold with an open hand?', { reference: 'James 4:13-17' }),
  L('Wealth That Fades', 'James warns the rich that their stored wealth is rotting and their unpaid workers are crying out. Treasure hoarded becomes witness against us.', 'How are you using what you have been given?',
    { reference: 'James 5:1-6', excerpt: JM(5, 3, 'Your gold and silver is cankered; and the rust of them shall be a witness against you, and shall eat your flesh as it were fire. Ye have heaped treasure together for the last days.'),
      poll: P('What do you find hardest to share?', 'Money', 'Time', 'Attention', 'Credit') }),
  L('Be Patient', 'The farmer waits for the early and late rains, and James says to wait like that. Job is held up as an example of steadfastness.', 'What are you impatient about right now?', { reference: 'James 5:7-11' }),
  L('Honest Words', 'James asks for plain speech: let yes be yes and no be no. Integrity needs no oaths to back it up.', 'Where could your words be more plainly true?',
    { reference: 'James 5:12', excerpt: JM(5, 12, 'But above all things, my brethren, swear not, neither by heaven, neither by the earth, neither by any other oath: but let your yea be yea; and your nay, nay; lest ye fall into condemnation.') }),
  L('Prayer in Every Season', 'Sick, cheerful or burdened, there is a response for each: pray, sing, call the elders. Elijah is held up as proof that ordinary people can pray with power.', 'What season are you in, and how will you pray in it?', { reference: 'James 5:13-18' }),
  L('Bringing One Back', 'James ends with a wanderer and the friend who turns him around. Helping someone back is among the best things a believer can do.', 'Who might you gently help come back?',
    { reference: 'James 5:19-20', excerpt: JM(5, 20, 'Let him know, that he which converteth the sinner from the error of his way shall save a soul from death, and shall hide a multitude of sins.'),
      poll: P('How do you reach out to a wandering friend?', 'A call', 'A visit', 'A prayer', 'A letter') }),
]

const PH = inBook('Philippians', 50)
const PHILIPPIANS: LessonContent[] = [
  L('Thankful for Partners', 'Paul writes from prison and begins with thanks. He is sure the work God started in these friends will be finished.', 'Whom are you thankful for, and have you told them?',
    { reference: 'Philippians 1:1-11', excerpt: PH(1, 6, 'Being confident of this very thing, that he which hath begun a good work in you will perform it until the day of Jesus Christ:') }),
  L('A Prayer for Love', 'Paul prays that love will grow along with knowledge and discernment. Maturity is love that knows what matters.', 'What would it mean for your love to grow in wisdom?', { reference: 'Philippians 1:9-11' }),
  L('To Live Is Christ', 'Paul does not know whether he will live or die, and he is content either way. Living is Christ and dying is more of him.', 'What would you say you are living for?',
    { reference: 'Philippians 1:12-26', excerpt: PH(1, 21, 'For to me to live is Christ, and to die is gain.'),
      poll: P('What gives your days the most meaning?', 'Family', 'Work', 'Faith', 'Friends') }),
  L('Standing Firm Together', 'Paul asks the church to stand in one spirit and not be frightened by opponents. Unity gives courage.', 'Who stands beside you when things are hard?', { reference: 'Philippians 1:27-30' }),
  L('The Mind of Christ', 'Paul urges humility and points to Christ, who gave up status to serve. The attitude of Jesus is the model.', 'Where could you put someone else first?',
    { reference: 'Philippians 2:1-11', excerpt: PH(2, 5, 'Let this mind be in you, which was also in Christ Jesus:'),
      poll: P('Which attitude is hardest for you?', 'Humility', 'Patience', 'Service', 'Gentleness') }),
  L('Working It Out', 'Salvation is received as a gift and then lived out with reverence. God is at work in us, both to want and to do what pleases him.', 'What is God working in you at the moment?', { reference: 'Philippians 2:12-13' }),
  L('Shining Like Stars', 'Paul asks the church to do everything without grumbling and to shine like lights in a dark world. Contentment is a kind of witness.', 'What would change if you stopped complaining for a week?',
    { reference: 'Philippians 2:14-16', excerpt: PH(2, 14, 'Do all things without murmurings and disputings:', 'That ye may be blameless and harmless, the sons of God, without rebuke, in the midst of a crooked and perverse nation, among whom ye shine as lights in the world;') }),
  L('Faithful Friends', 'Timothy and Epaphroditus are held up as people who cared for others and risked much. Paul asks the church to honour such friends.', 'Who has been a faithful friend to you?', { reference: 'Philippians 2:19-30' }),
  L('Loss and Gain', 'Paul lists his credentials and calls them loss compared with knowing Christ. What the world values pales next to him.', 'What do you rely on that you might count as loss?',
    { reference: 'Philippians 3:1-11', excerpt: PH(3, 7, 'But what things were gain to me, those I counted loss for Christ.'),
      poll: P('What do you lean on most?', 'Reputation', 'Achievement', 'Money', 'Relationships') }),
  L('Pressing On', 'Paul does not claim to have arrived. He forgets what is behind and strains toward what is ahead.', 'What do you need to forget so you can press forward?', { reference: 'Philippians 3:12-16' }),
  L('Citizens of Heaven', 'Paul reminds the church that its true home is elsewhere. We wait for a Saviour who will make us new.', 'How would your week look if you lived as a citizen of heaven?',
    { reference: 'Philippians 3:17-21', excerpt: PH(3, 20, 'For our conversation is in heaven; from whence also we look for the Saviour, the Lord Jesus Christ:'),
      poll: P('What helps you remember where you belong?', 'Worship', 'Scripture', 'Fellowship', 'Silence') }),
  L('Mending a Quarrel', 'Two women in the church had fallen out, and Paul pleaded with them to agree. He asked others to help them reconcile.', 'Is there a quarrel you could help to mend?', { reference: 'Philippians 4:1-3' }),
  L('Rejoice Always', 'Paul repeats the command to rejoice, and ties it to gentleness. Joy here is a choice that does not depend on mood.', 'What is one thing you can rejoice in today?',
    { reference: 'Philippians 4:4-7', excerpt: PH(4, 4, 'Rejoice in the Lord alway: and again I say, Rejoice.', 'Let your moderation be known unto all men. The Lord is at hand.') }),
  L('Think on These Things', 'What we dwell on shapes us. Paul gives a list of true, honourable and lovely things to fill the mind.', 'What have you been feeding your mind lately?', { reference: 'Philippians 4:8-9' }),
  L('Learning Contentment', 'Paul says he has learned to be content in every circumstance, and it was a lesson, not a gift of temperament.', 'Where do you most need to learn contentment?',
    { reference: 'Philippians 4:10-13', excerpt: PH(4, 11, 'Not that I speak in respect of want: for I have learned, in whatsoever state I am, therewith to be content.'),
      poll: P('What disturbs your contentment?', 'Comparison', 'Wanting more', 'Worry', 'Tiredness') }),
  L('God Supplies', 'Paul thanks the church for its gifts and promises that God will supply every need. The letter ends with a blessing.', 'What need are you trusting God to meet?', { reference: 'Philippians 4:14-23' }),
]

const RT = inBook('Ruth', 8)
const ES = inBook('Esther', 17)
const RUTH_ESTHER: LessonContent[] = [
  L('Famine and Loss', 'The book of Ruth opens in a time of famine and ends with death in a foreign land. Naomi arrives at the lowest point of her story.', 'What loss is shaping your story?',
    { reference: 'Ruth 1:1-5', excerpt: RT(1, 1, 'Now it came to pass in the days when the judges ruled, that there was a famine in the land. And a certain man of Bethlehemjudah went to sojourn in the country of Moab, he, and his wife, and his two sons.') }),
  L('Turning Toward Home', 'Hearing that the Lord had visited his people, Naomi decided to return. Her daughters-in-law had to decide whether to follow.', 'What has you turning back toward home?', { reference: 'Ruth 1:6-13' }),
  L('Wherever You Go', 'Ruth refused to leave Naomi and made a vow of loyalty that has been repeated ever since. Her choice began a new family.', 'Who has shown you this kind of loyalty?',
    { reference: 'Ruth 1:14-18', excerpt: RT(1, 16, 'And Ruth said, Intreat me not to leave thee, or to return from following after thee: for whither thou goest, I will go; and where thou lodgest, I will lodge: thy people shall be my people, and thy God my God:'),
      poll: P('What makes loyalty hard?', 'Cost', 'Distance', 'Disagreement', 'Fatigue') }),
  L('Bitter and Empty', 'Back in Bethlehem Naomi asked to be called Mara, which means bitter. Honest grief is not a lack of faith.', 'What honest word could you say about your own pain?', { reference: 'Ruth 1:19-22' }),
  L('Gleaning in the Field', 'Ruth went to pick up leftover grain and landed in Boaz\'s field. Boaz noticed her loyalty and prayed for her.', 'What ordinary work has put you where you needed to be?',
    { reference: 'Ruth 2:1-13', excerpt: RT(2, 12, 'The LORD recompense thy work, and a full reward be given thee of the LORD God of Israel, under whose wings thou art come to trust.'),
      poll: P('Where have you felt sheltered?', 'In a person', 'In a place', 'In prayer', 'In a promise') }),
  L('Kindness at the Table', 'Boaz invited Ruth to eat with his workers and left extra grain for her. Quiet kindness often carries more than speeches.', 'Whose table could you make room at?', { reference: 'Ruth 2:14-23' }),
  L('At the Threshing Floor', 'Naomi sent Ruth to ask Boaz to act as kinsman. He answered with respect and a promise to do what was right.', 'Who has treated you with honour at a vulnerable moment?',
    { reference: 'Ruth 3', excerpt: RT(3, 11, 'And now, my daughter, fear not; I will do to thee all that thou requirest: for all the city of my people doth know that thou art a virtuous woman.') }),
  L('The Kinsman at the Gate', 'Boaz went to the city gate and settled the matter in front of the elders. He did what was right in the open.', 'Where might doing right require speaking in public?', { reference: 'Ruth 4:1-12' }),
  L('A Child Is Born', 'Ruth and Boaz had a son, and the women of Bethlehem blessed Naomi. A line that led to David began with a foreign widow.', 'How has God turned an ending in your life into a start?',
    { reference: 'Ruth 4:13-22', excerpt: RT(4, 14, 'And the women said unto Naomi, Blessed be the LORD, which hath not left thee this day without a kinsman, that his name may be famous in Israel.'),
      poll: P('What story of redemption is closest to you?', 'My own', 'A friend\'s', 'A family member\'s', 'One in Scripture') }),
  L('The Queen Refuses', 'In Persia the king held a banquet that lasted months, and Queen Vashti declined his summons. The throne room was in turmoil.', 'When has saying no cost you something?', { reference: 'Esther 1' }),
  L('A New Queen', 'Esther was an orphan raised by her cousin Mordecai, and she was taken into the palace. Her hidden background was kept quiet.', 'What background of yours might God use in surprising ways?',
    { reference: 'Esther 2', excerpt: ES(2, 7, 'And he brought up Hadassah, that is, Esther, his uncle\'s daughter: for she had neither father nor mother, and the maid was fair and beautiful; whom Mordecai, when her father and mother were dead, took for his own daughter.'),
      poll: P('Who raised you in faith?', 'Parents', 'A relative', 'A mentor', 'Myself') }),
  L('Haman\'s Plot', 'Haman was offended that Mordecai would not bow, and he persuaded the king to condemn the whole Jewish people. Pride can poison a city.', 'What offence have you let grow into resentment?', { reference: 'Esther 3' }),
  L('Mordecai Mourns', 'When he learned of the decree, Mordecai tore his clothes and wept in the city. Public sorrow reached the queen inside the palace.', 'How do you respond when you hear bad news?',
    { reference: 'Esther 4:1-9', excerpt: ES(4, 1, 'When Mordecai perceived all that was done, Mordecai rent his clothes, and put on sackcloth with ashes, and went out into the midst of the city, and cried with a loud and a bitter cry;') }),
  L('For Such a Time', 'Mordecai asked Esther whether she had come to the kingdom for a moment like this. She chose to go, whatever it cost.', 'What moment might you have been placed for?', { reference: 'Esther 4:10-17' }),
  L('Approaching the King', 'Esther went to the king uninvited, and he held out the golden sceptre. She asked only that he and Haman come to a banquet.', 'What wise first step could you take before a hard conversation?',
    { reference: 'Esther 5:1-8', excerpt: ES(5, 2, 'And it was so, when the king saw Esther the queen standing in the court, that she obtained favour in his sight: and the king held out to Esther the golden sceptre that was in his hand. So Esther drew near, and touched the top of the sceptre.'),
      poll: P('What do you do before a hard conversation?', 'Pray', 'Plan', 'Ask for advice', 'Rehearse') }),
  L('A Sleepless Night', 'The king could not sleep and had the records read to him. A forgotten act of loyalty was remembered, and the tide began to turn.', 'What good deed of yours might yet be remembered?', { reference: 'Esther 6' }),
  L('The Banquet Turns', 'At the second banquet Esther named Haman as the enemy and asked for her life and her people\'s. The one who planned the trap was caught in it.', 'What truth have you needed to say plainly?',
    { reference: 'Esther 7', excerpt: ES(7, 3, 'Then Esther the queen answered and said, If I have found favour in thy sight, O king, and if it please the king, let my life be given me at my petition, and my people at my request:'),
      poll: P('How easy is it for you to speak up?', 'Easy', 'Takes courage', 'Very difficult', 'Depends on who') }),
  L('A Decree of Hope', 'The first decree could not be revoked, so a second was written to let the Jews defend themselves. Hope arrived by letter and by horse.', 'What sign of hope have you received recently?', { reference: 'Esther 8' }),
  L('Sorrow Turned to Joy', 'The Jews gained relief from their enemies, and they set apart the days of Purim for feasting and giving to the poor. Remembering is a discipline.', 'What turn from sorrow to joy do you want to remember?',
    { reference: 'Esther 9:20-32', excerpt: ES(9, 22, 'As the days wherein the Jews rested from their enemies, and the month which was turned unto them from sorrow to joy, and from mourning into a good day: that they should make them days of feasting and joy, and of sending portions one to another, and gifts to the poor.') }),
  L('Mordecai\'s Greatness', 'The book closes with Mordecai second to the king, seeking the good of his people. Real influence serves others.', 'How could you use your influence for those with less?', { reference: 'Esther 10' }),
]

const LORDS_PRAYER: LessonContent[] = [
  L('Going to the Closet', 'Jesus begins with where to pray: a private room, a shut door, the Father who sees what is hidden. Prayer starts with the audience.', 'Where is your quietest room, and when could you go there?',
    { reference: 'Matthew 6:5-6', excerpt: MT(6, 6, 'But thou, when thou prayest, enter into thy closet, and when thou hast shut thy door, pray to thy Father which is in secret; and thy Father which seeth in secret shall reward thee openly.') }),
  L('Few Words Are Enough', 'The Father knows what you need before you ask, so there is no need to talk your way toward him. Short, true prayers are welcome.', 'What would a one-sentence prayer from you sound like?', { reference: 'Matthew 6:7-8' }),
  L('Our Father', 'The prayer starts with a family word. We come to God as a father, and as part of a group that says our, not my.', 'What does it mean to you to call God your Father?',
    { reference: 'Matthew 6:9', excerpt: MT(6, 9, 'After this manner therefore pray ye: Our Father which art in heaven, Hallowed be thy name.'),
      poll: P('What word best describes how you see God?', 'Father', 'King', 'Friend', 'Shepherd') }),
  L('Hallowed Be Thy Name', 'To hallow a name is to treat it as holy. The first request is that God would be honoured above everything else.', 'How could you treat God\'s name with more honour?', { reference: 'Matthew 6:9' }),
  L('Thy Kingdom Come', 'We ask that the rule of God would reach into our streets and homes. This is a prayer that the world be set right.', 'Where would you like to see God\'s kingdom arrive?',
    { reference: 'Matthew 6:10', excerpt: MT(6, 10, 'Thy kingdom come, Thy will be done in earth, as it is in heaven.'),
      poll: P('Where do you long for God\'s rule?', 'My home', 'My community', 'My work', 'The world') }),
  L('Your Will, Not Mine', 'Praying for his will to be done is an act of surrender. We lay down our plans and ask to share his.', 'What plan do you need to open to his will?', { reference: 'Matthew 6:10' }),
  L('Our Daily Bread', 'The prayer asks for today\'s bread, not next year\'s stockpile. Daily dependence keeps us close.', 'What do you need today, and have you asked?',
    { reference: 'Matthew 6:11', excerpt: MT(6, 11, 'Give us this day our daily bread.') }),
  L('Forgive Us Our Debts', 'We ask to be forgiven the way we forgive. The petition ties receiving mercy to giving it.', 'What debt have you been carrying that you need released?', { reference: 'Matthew 6:12' }),
  L('Forgiven, So Forgiving', 'Jesus comes back to forgiveness after the prayer, because he knows how much we need to hear it. The one forgiven passes it on.', 'Who could you begin to forgive this week?',
    { reference: 'Matthew 6:14-15', excerpt: MT(6, 14, 'For if ye forgive men their trespasses, your heavenly Father will also forgive you:'),
      poll: P('What makes forgiving hardest?', 'The hurt', 'Pride', 'No apology', 'Fear of being hurt again') }),
  L('Lead Us Not Into Temptation', 'We admit that we are weak and ask to be steered away from places where we fall. Humility is the beginning of strength.', 'Where do you most need to be steered away?', { reference: 'Matthew 6:13' }),
  L('Deliver Us From Evil', 'The prayer ends with a request for rescue and a statement of who rules. The final words give praise for kingdom, power and glory.', 'What do you need delivered from, and what do you want to praise?',
    { reference: 'Matthew 6:13', excerpt: MT(6, 13, 'And lead us not into temptation, but deliver us from evil: For thine is the kingdom, and the power, and the glory, for ever. Amen.'),
      poll: P('What do you most need rescue from?', 'Worry', 'Temptation', 'Conflict', 'Loneliness') }),
  L('Kingdom, Power, Glory', 'Three words close the prayer and put everything back in its place. The kingdom, the power and the glory are his, and he is trustworthy.', 'Which of the three do you most want to rest in?', { reference: 'Matthew 6:13' }),
  L('The Weight of Unforgiveness', 'Jesus warns that refusing to forgive blocks us from receiving it. The warning is a mercy, because it points to freedom.', 'What would it cost you to let this go?',
    { reference: 'Matthew 6:15', excerpt: MT(6, 15, 'But if ye forgive not men their trespasses, neither will your Father forgive your trespasses.') }),
  L('Praying It Every Day', 'The prayer is a pattern, not a spell. Pray it slowly this week, one line at a time, and let each phrase open into your own words.', 'Which line will you linger on first?', { reference: 'Matthew 6:9-13' }),
]

export const STUDY_CONTENT: Record<string, LessonContent[]> = {
  'Foundations of Faith': FOUNDATIONS,
  'Walking Through John': JOHN,
  'The Sermon on the Mount': SERMON,
  'Psalms of Ascent': ASCENT,
  'Acts: The Early Church': ACTS,
  'Prayer That Changes Things': PRAYER,
  'Parables of Jesus': PARABLES,
  'Genesis: Beginnings': GENESIS,
  'James: Faith at Work': JAMES,
  'Philippians: Joy': PHILIPPIANS,
  'Ruth and Esther': RUTH_ESTHER,
  'The Lord’s Prayer': LORDS_PRAYER,
}

/** The lessons of a study, in order; throws when no content is committed for `programName`. */
export function studyLessons(programName: string): LessonContent[] {
  const lessons = STUDY_CONTENT[programName]
  if (!lessons) throw new Error(`No study content for "${programName}"`)
  return lessons
}
