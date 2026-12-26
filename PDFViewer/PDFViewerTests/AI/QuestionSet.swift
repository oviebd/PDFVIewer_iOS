//
//  QuestionSet.swift
//  PDFViewerTests
//
//  A made-up handbook and questions about it with known answers. Used with Apple's
//  real model, to see whether an iOS update made the answers better or worse.
//

import Foundation

struct TestQuestion {
    let text: String
    /// Pages that answer it. Empty when the handbook doesn't.
    let pages: Set<Int>
    /// One of these is in a correct answer.
    var facts: [String] = []
}

enum QuestionSet {
    static let questions: [TestQuestion] = [
        .init(text: "How much does a yearly adult membership cost?", pages: [1], facts: ["48"]),
        .init(text: "How old do you have to be to row without an adult?", pages: [1], facts: ["16", "sixteen"]),
        .init(text: "What time does the boathouse close on Sundays?", pages: [2], facts: ["5", "17"]),
        .init(text: "Where can I find the spare key?", pages: [2], facts: ["blue", "Nadia", "bakery"]),
        .init(text: "How many days ahead can I reserve a boat?", pages: [3], facts: ["10", "ten"]),
        .init(text: "What happens if I don't show up for my reservation?", pages: [3], facts: ["6", "six", "two"]),
        .init(text: "At what wind speed do we have to stay on land?", pages: [4], facts: ["28"]),
        .init(text: "Do I need to wear a life jacket in October?", pages: [4], facts: ["yes", "must", "required", "October"]),
        .init(text: "Which boat is best for beginners?", pages: [5], facts: ["Heron"]),
        .init(text: "How many people fit in the Kingfisher?", pages: [5], facts: ["4", "four"]),
        .init(text: "What should I do when someone falls in the water?", pages: [6], facts: ["112", "throw", "ring", "line"]),
        .init(text: "Where is the first aid kit?", pages: [6], facts: ["workshop"]),
        .init(text: "Who do I tell about a damaged oar?", pages: [7], facts: ["Tomas", "red"]),
        .init(text: "How often is the hull varnished?", pages: [7], facts: ["two years", "second", "every other", "2 years"]),
        .init(text: "How long is the evening tour to the mill?", pages: [8], facts: ["7", "seven"]),
        .init(text: "Where may we not land during the breeding season?", pages: [8], facts: ["Reed Island", "Reed"]),
        .init(text: "What is the prize for winning the autumn race?", pages: [9], facts: ["oar", "boat"]),
        .init(text: "When is the general meeting?", pages: [10], facts: ["February", "March"]),
        .init(text: "How do I cancel my membership?", pages: [10], facts: ["writ", "30", "November"]),
        .init(text: "How much money did the club spend on the new dock?", pages: [11], facts: ["19", "400"]),
        // The handbook says nothing about these, though some come close.
        .init(text: "What is the Wi-Fi password in the boathouse?", pages: []),
        .init(text: "How much does it cost to rent a motorboat?", pages: []),
        .init(text: "Are dogs allowed on the boats?", pages: []),
        .init(text: "What is the capital of Portugal?", pages: []),
        .init(text: "Who founded the club?", pages: []),
        .init(text: "What is the phone number of the bakery?", pages: []),
        .init(text: "Which brand of varnish is used?", pages: []),
        .init(text: "How deep is the lake at its deepest point?", pages: []),
        .init(text: "Is there a discount for students?", pages: []),
        .init(text: "How do I change the language of this app?", pages: []),
    ]

    static let pages: [String] = [
        """
        1 Membership
        The Lindholm Rowing Club is open to everyone who can swim 200 metres. An adult membership costs 48 euros a year and runs from 1 January \
        to 31 December. People who join after 1 July pay half. Children up to 15 pay 20 euros. A family with any number of children pays 95 euros.
        New members send the form from the noticeboard to the treasurer, Ilse Brandt, and get a card within two weeks. The card opens the gate, \
        but not the boathouse. Lost cards cost 8 euros.
        Members from the age of 16 may take a boat out on their own. Anyone younger rows with an adult member in the same boat. A swimming \
        certificate is needed at any age. Guests may come along twice a season for free and pay 5 euros for each visit after that. The member \
        who brings a guest is responsible for them and enters their name in the logbook.
        """,
        """
        2 The boathouse
        The boathouse stands at the north end of the lake, next to the car park. From April to September it is open from 7 in the morning to \
        9 in the evening on weekdays and Saturdays. On Sundays it closes at 5 in the afternoon, so that the volunteers get home for dinner. \
        In winter it is open on Saturdays only, from 10 to 3.
        Everyone who opens the boathouse signs the list by the door. The last one to leave switches off the heating, checks that the slipway \
        gate is locked and turns the sign to CLOSED.
        A spare key hangs in the blue cabinet at the bakery across the road. Ask for Nadia and show your membership card. The key goes back \
        the same day. Changing rooms and showers are on the upper floor. The lockers take a 1 euro coin, which you get back. Bags left \
        overnight are put in the lost property box and given away at the end of the month.
        """,
        """
        3 Reserving a boat
        Boats are reserved in the logbook on the desk or by calling the club during opening hours. You can reserve up to 10 days ahead, for \
        at most three hours a day. On public holidays the limit is two hours, because many people want to row.
        Write down your name, the boat, the time and where you plan to go. Someone who is not there 20 minutes after the start loses the \
        boat to whoever is waiting. People who don't show up and don't cancel pay 6 euros. After the third time in a season they can't \
        reserve for a month.
        Racing crews train on Tuesday and Thursday evenings between 6 and 8. During those hours the two racing boats are not available to \
        others. Groups of more than eight people ask the harbour master at least three weeks ahead, because extra boats have to be brought \
        from the winter shed.
        """,
        """
        4 Weather and clothing
        Before every trip, look at the flag on the jetty. Green means go. Yellow means stay within 300 metres of the shore. Red means nobody \
        leaves. The flag is changed by the harbour master, but every rower decides for themselves whether the weather is good enough.
        Nobody rows when the wind is stronger than 28 kilometres an hour, in fog, or when thunder can be heard. If a storm comes up while \
        you are on the lake, go to the nearest shore, not back to the boathouse. Pull the boat out of the water and wait.
        Life jackets are required for everyone from 1 October to 30 April, when the water is colder than 15 degrees. In summer they are \
        required for anyone under 16 and recommended for the rest. They hang behind the door, sorted by weight. Wear shoes that can get wet. \
        Loose scarves and long coats are dangerous near the oarlocks.
        """,
        """
        5 The boats
        The club owns nine boats. The two Herons are wide and steady and forgive most mistakes, which makes them the right choice for \
        beginners. Each takes two people. The three Grebes are lighter and faster, for rowers who have finished the basic course.
        The Kingfisher is the largest boat. It has room for four rowers and a person who steers, and it is the only one that may carry \
        luggage for longer tours. It weighs 90 kilos, so it takes four people to carry it to the water.
        The two racing boats, Swift and Tern, are narrow and tip over easily. Only members who passed the racing test may use them. The \
        ninth boat, the Coot, is a flat work boat for repairs to the jetty and is not lent out. Every boat has its own pair of oars with the \
        same colour as its bow. Please don't mix them.
        """,
        """
        6 Accidents
        If someone falls in, stay calm and stop rowing. Throw the rescue line that lies under the back seat and let them hold on to the \
        back of the boat, never to the side, or the boat will tip over too. Row slowly to the shore. Don't jump in after them.
        If the person can't hold on, call 112 at once and give the number on the nearest yellow post. There are fourteen posts around the \
        lake. The rescue service needs about twelve minutes to get here.
        The first aid kit hangs in the workshop, to the left of the door. A second, smaller one is on board the Kingfisher. The \
        defibrillator is on the outside wall of the car park toilet and opens without a key. Write every accident in the red book, even \
        if nobody was hurt. The committee reads it every month to see what can be made safer.
        """,
        """
        7 Care and repairs
        Rinse the boat with fresh water after every trip, dry it with a cloth and put it back on its own rack with the bow towards the \
        window. Sand in the sliding seats is the most common cause of damage.
        Tell Tomas, who looks after the workshop, about anything that is broken: a cracked oar, a loose screw, a leak. Hang a red tag on it \
        so that nobody takes it out. Don't repair anything yourself, however small it seems. Small repairs are done within a week. During \
        that time you may switch to another boat of the same kind.
        The wooden hulls are sanded and varnished every two years, in January, when the workshop is heated. The oars are varnished every \
        spring. Volunteers are always welcome and get soup at noon. Twelve hours of work in a year earn a free guest visit for each hour, \
        up to a limit of twelve.
        """,
        """
        8 Tours
        Three routes are marked on the map in the hall. The short round follows the shore to the chapel and back, 3 kilometres, and takes \
        about 45 minutes. The evening tour to the old mill is 7 kilometres long and passes the heron colony. Take a lamp from August on, \
        because it gets dark before you are back.
        The long tour goes through the lock to the neighbouring lake and takes a whole day, 22 kilometres in all. The lock is free but is \
        only staffed between 9 and 4. Tie the boat at both ends and never to the ladder.
        Between 15 March and 30 June, landing on Reed Island is forbidden, because birds breed there. Keep 50 metres away. Picnics are \
        welcome on the meadow by the mill, where there are tables and a toilet. Fires are not allowed anywhere on the shore. Take your \
        rubbish home.
        """,
        """
        9 Races and parties
        The season opens on the last Sunday in April with a breakfast on the jetty. Bring something to share. The summer party is on the \
        first Saturday in July, with music until eleven.
        The autumn race takes place on the third Saturday in September. The course is 2 kilometres long and starts at the chapel. Teams of \
        two draw their boat by lot in the morning. The winners get a painted oar with their names on it, which hangs in the hall for a \
        year. The team that comes last buys the first round of drinks.
        Four times a year there is a repair day with a shared lunch. The dates are on the noticeboard. For all parties, please help to \
        set up from two hours before or to clean up after. Neighbours have asked us to keep cars out of Mill Lane, so come by bicycle or \
        park behind the school.
        """,
        """
        10 How the club is run
        The committee has five people: the chair, the treasurer, the harbour master, the secretary and someone who speaks for the younger \
        members. They are elected for two years and meet on the first Monday of the month. Anyone may listen in.
        The general meeting is held in the last week of February in the school hall. All members from the age of 14 may vote. Proposals \
        must reach the secretary four weeks before.
        To end your membership, write to the secretary before 30 November. It then ends on 31 December. Without a letter it goes on for \
        another year. Money is not paid back for part of a year, except when someone moves more than 50 kilometres away. Members who put \
        others in danger can be told to stay away for up to six months. They can appeal to the general meeting.
        """,
        """
        11 Money
        Last year the club received 14,200 euros from memberships, 2,100 euros from guests and parties and 6,000 euros from the town. The \
        town's money may only be spent on lessons for schools.
        The largest cost was the new dock, at 19,400 euros. It was paid from the savings of the past six years. Insurance for the boats \
        came to 1,850 euros and electricity and heating to 1,320 euros. Varnish, rope and spare parts cost 940 euros.
        Next year the committee wants to save for a second Kingfisher, which will cost around 11,000 euros. Gifts are welcome and can be \
        deducted from tax. The treasurer sends a receipt for anything above 25 euros. The full accounts lie in the office and can be read \
        by any member. Two members who are not on the committee check them every January.
        """,
    ]
}
